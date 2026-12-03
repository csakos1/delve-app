package hu.csakos.delve

import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.min

/**
 * Reading answers aloud (V3c): the `hu.csakos.delve/speech` channel of the
 * assistant's surface.
 *
 * The computer's voice comes from Dart as PCM16 mono, one chunk per segment
 * of an answer (POST /tts), and plays through one AudioTrack per answer, so
 * the segments follow each other without a gap. When the computer cannot
 * speak, the phone's own voice (TextToSpeech, Hungarian) reads the segments.
 * Other apps' sound ducks meanwhile (transient may-duck audio focus).
 *
 * From Dart: "begin" → null (the audio focus); "write" {pcm, rate} → "ok"
 * once the chunk is taken (the track's buffer is short: most of it has been
 * heard by then) or "stopped"; "drain" → "ok" when everything written has
 * been heard, or "stopped"; "say" {text} → "ok" when the phone has said it,
 * "stopped", or "unavailable" (no Hungarian voice on the phone); "stop" →
 * null: silence at once, every waiting call answers "stopped"; "end" → null
 * (the focus goes back).
 */
class SpeechChannel(activity: Activity, messenger: BinaryMessenger) {
    private val context: Context = activity.applicationContext
    private val channel = MethodChannel(messenger, NAME)
    private val main = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val worker: ExecutorService = Executors.newSingleThreadExecutor { r ->
        Thread(r, "delve-speech").apply { isDaemon = true }
    }

    /** Bumped by every stop: work of an earlier answer answers "stopped". */
    @Volatile
    private var generation = 0

    // the computer's voice - only the worker thread touches the track,
    // except pause + flush on stop
    @Volatile
    private var track: AudioTrack? = null
    private var trackRate = 0
    private var framesWritten = 0L

    // the phone's voice
    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean? = null // null: starting
    private val waitingForTts = mutableListOf<() -> Unit>()
    private val utterances = mutableMapOf<String, MethodChannel.Result>()
    private var utteranceSeq = 0

    private var focus: AudioFocusRequest? = null
    private var disposed = false

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "begin" -> {
                    requestFocus()
                    result.success(null)
                }
                "write" -> {
                    val pcm = call.argument<ByteArray>("pcm")
                    val rate = call.argument<Int>("rate")
                    if (pcm == null || rate == null || rate !in 8000..48000) {
                        result.error("args", "pcm and rate", null)
                    } else {
                        write(pcm, rate, result)
                    }
                }
                "drain" -> drain(result)
                "say" -> {
                    val text = call.argument<String>("text")
                    if (text.isNullOrBlank()) result.error("args", "text", null) else say(text, result)
                }
                "stop" -> {
                    stop()
                    result.success(null)
                }
                "end" -> {
                    abandonFocus()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun answer(result: MethodChannel.Result, value: Any?) {
        main.post { answerNow(result, value) }
    }

    /** On the main thread. */
    private fun answerNow(result: MethodChannel.Result, value: Any?) {
        try {
            result.success(value)
        } catch (e: Exception) {
            // the engine is gone
        }
    }

    /** Work for the worker thread; none once the surface is gone. */
    private fun onWorker(block: () -> Unit): Boolean {
        if (worker.isShutdown) return false
        return try {
            worker.execute(block)
            true
        } catch (e: Exception) {
            false
        }
    }

    // --- the computer's voice ------------------------------------------------

    private fun write(pcm: ByteArray, rate: Int, result: MethodChannel.Result) {
        val mine = generation
        val queued = onWorker {
            if (mine != generation) {
                answer(result, STOPPED)
                return@onWorker
            }
            val t = trackFor(rate)
            if (t == null) {
                answer(result, STOPPED)
                return@onWorker
            }
            // in slices, so that a stop is seen within one of them
            var off = 0
            val slice = rate / 5 * 2 // 200 ms
            while (off < pcm.size && mine == generation) {
                val n = try {
                    t.write(pcm, off, min(slice, pcm.size - off), AudioTrack.WRITE_BLOCKING)
                } catch (e: Exception) {
                    -1
                }
                if (n < 0) break
                off += n
            }
            framesWritten += off / 2
            answer(result, if (mine == generation && off >= pcm.size) OK else STOPPED)
        }
        if (!queued) answerNow(result, STOPPED)
    }

    /** The track of this answer at [rate]; a different rate drains the old one first. */
    private fun trackFor(rate: Int): AudioTrack? {
        track?.let { if (trackRate == rate) return it }
        drainNow(generation)
        release()
        val min = AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
        if (min <= 0) return null
        val t = try {
            AudioTrack.Builder()
                .setAudioAttributes(attributes())
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(rate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setTransferMode(AudioTrack.MODE_STREAM)
                .setBufferSizeInBytes(max(min, rate / 2 * 2)) // ~0.5 s
                .build()
        } catch (e: Exception) {
            return null
        }
        if (t.state != AudioTrack.STATE_INITIALIZED) {
            t.release()
            return null
        }
        t.play()
        track = t
        trackRate = rate
        framesWritten = 0
        return t
    }

    private fun drain(result: MethodChannel.Result) {
        val mine = generation
        val queued = onWorker {
            val heard = drainNow(mine)
            if (heard) release()
            answer(result, if (heard && mine == generation) OK else STOPPED)
        }
        if (!queued) answerNow(result, STOPPED)
    }

    /** On the worker: waits until the track has played what it was given. */
    private fun drainNow(mine: Int): Boolean {
        val t = track ?: return mine == generation
        val total = framesWritten
        val deadline = System.currentTimeMillis() + total * 1000 / max(trackRate, 1) + 2000
        while (mine == generation && System.currentTimeMillis() < deadline) {
            val head = try {
                t.playbackHeadPosition.toLong() and 0xffffffffL
            } catch (e: Exception) {
                break
            }
            if (head >= total) break
            Thread.sleep(20)
        }
        return mine == generation
    }

    /** On the worker. */
    private fun release() {
        val t = track ?: return
        track = null
        trackRate = 0
        framesWritten = 0
        try {
            t.stop()
        } catch (e: Exception) {
            // not playing
        }
        t.release()
    }

    // --- the phone's voice ---------------------------------------------------

    private fun say(text: String, result: MethodChannel.Result) {
        val mine = generation
        withTts { ok ->
            val t = tts
            if (mine != generation) {
                answerNow(result, STOPPED)
            } else if (!ok || t == null) {
                answerNow(result, UNAVAILABLE)
            } else {
                val id = "s${++utteranceSeq}"
                utterances[id] = result
                if (t.speak(text, TextToSpeech.QUEUE_ADD, null, id) != TextToSpeech.SUCCESS) {
                    utterances.remove(id)
                    answerNow(result, UNAVAILABLE)
                }
            }
        }
    }

    /** [then] on the main thread once the phone's voice is up (true) or cannot be (false). */
    private fun withTts(then: (Boolean) -> Unit) {
        when (ttsReady) {
            true -> then(true)
            false -> then(false)
            null -> {
                waitingForTts += { then(ttsReady == true) }
                if (tts == null) startTts()
            }
        }
    }

    private fun startTts() {
        tts = TextToSpeech(context) { status ->
            main.post {
                val t = tts
                var ok = status == TextToSpeech.SUCCESS && t != null
                if (ok && t != null) {
                    val lang = t.setLanguage(Locale("hu", "HU"))
                    ok = lang != TextToSpeech.LANG_MISSING_DATA && lang != TextToSpeech.LANG_NOT_SUPPORTED
                    t.setAudioAttributes(attributes())
                    t.setOnUtteranceProgressListener(progress)
                }
                ttsReady = ok
                val waiting = waitingForTts.toList()
                waitingForTts.clear()
                waiting.forEach { it() }
            }
        }
    }

    private val progress = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String?) {}

        override fun onDone(utteranceId: String?) = finished(utteranceId, OK)

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String?) = finished(utteranceId, UNAVAILABLE)

        override fun onError(utteranceId: String?, errorCode: Int) = finished(utteranceId, UNAVAILABLE)

        override fun onStop(utteranceId: String?, interrupted: Boolean) = finished(utteranceId, STOPPED)
    }

    private fun finished(id: String?, value: String) {
        main.post {
            val result = utterances.remove(id ?: return@post) ?: return@post
            answerNow(result, value)
        }
    }

    // --- both ------------------------------------------------------------------

    /** Silence at once; whatever waits answers "stopped". Main thread. */
    fun stop() {
        generation++
        track?.let {
            try {
                it.pause()
                it.flush()
            } catch (e: Exception) {
                // released meanwhile
            }
        }
        onWorker { release() }
        tts?.stop()
        val waiting = utterances.values.toList()
        utterances.clear()
        waiting.forEach { answerNow(it, STOPPED) }
    }

    private fun attributes(): AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANT)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private fun requestFocus() {
        if (focus != null) return
        if (Build.VERSION.SDK_INT >= 26) {
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(attributes())
                .build()
            try {
                audio.requestAudioFocus(req)
                focus = req
            } catch (e: Exception) {
                // it plays without
            }
        }
    }

    private fun abandonFocus() {
        val req = focus ?: return
        focus = null
        if (Build.VERSION.SDK_INT >= 26) {
            try {
                audio.abandonAudioFocusRequest(req)
            } catch (e: Exception) {
                // nothing to give back
            }
        }
    }

    /** The surface goes: silence, the phone's voice shut down. */
    fun dispose() {
        if (disposed) return
        disposed = true
        stop()
        abandonFocus()
        tts?.shutdown()
        tts = null
        ttsReady = null
        val waiting = waitingForTts.toList()
        waitingForTts.clear()
        waiting.forEach { it() }
        onWorker { release() }
        worker.shutdown()
        channel.setMethodCallHandler(null)
    }

    companion object {
        private const val NAME = "hu.csakos.delve/speech"
        private const val OK = "ok"
        private const val STOPPED = "stopped"
        private const val UNAVAILABLE = "unavailable"
    }
}
