package hu.csakos.delve

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.sqrt

/**
 * The microphone for speech to text (V3): 16 kHz mono PCM16, kept in memory
 * only – nothing is written anywhere. While it records, the level of every
 * 60 ms chunk (dBFS) goes to [onLevel] on the main thread; [stop] hands the
 * samples over. Other apps' sound pauses meanwhile (transient exclusive
 * audio focus), so music is not recorded with the question.
 */
class VoiceRecorder(
    private val context: Context,
    private val onLevel: (Double) -> Unit,
    private val onEnd: (String) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    @Volatile
    private var running = false
    private var record: AudioRecord? = null
    private var thread: Thread? = null
    private var pcm = ByteArrayOutputStream()
    private var focus: AudioFocusRequest? = null

    /** Bumped by every start, so a late callback of an earlier take is dropped. */
    @Volatile
    private var take = 0

    val recording: Boolean get() = running

    fun hasPermission(): Boolean =
        context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    /** Starts a take; null: it records, else why not (no_permission, busy, unavailable). */
    @SuppressLint("MissingPermission") // checked just before
    fun start(maxSeconds: Double): String? {
        if (running) return "busy"
        if (!hasPermission()) return "no_permission"
        val min = AudioRecord.getMinBufferSize(RATE, CHANNEL, ENCODING)
        if (min <= 0) return "unavailable"
        val r = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                RATE,
                CHANNEL,
                ENCODING,
                max(min, CHUNK * 2 * 4),
            )
        } catch (e: Exception) {
            return "unavailable"
        }
        if (r.state != AudioRecord.STATE_INITIALIZED) {
            r.release()
            return "unavailable"
        }
        requestFocus()
        try {
            r.startRecording()
        } catch (e: Exception) {
            r.release()
            abandonFocus()
            return "busy"
        }
        if (r.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
            r.release()
            abandonFocus()
            return "busy" // another app holds the microphone
        }
        val mine = ++take
        val limit = (maxSeconds.coerceIn(1.0, 600.0) * RATE).toLong() * 2
        val out = ByteArrayOutputStream(RATE * 2 * 8)
        pcm = out
        record = r
        running = true
        thread = Thread({ loop(r, out, limit, mine) }, "delve-voice").also { it.start() }
        return null
    }

    private fun loop(r: AudioRecord, out: ByteArrayOutputStream, limit: Long, mine: Int) {
        val buf = ShortArray(CHUNK)
        val bytes = ByteBuffer.allocate(CHUNK * 2).order(ByteOrder.LITTLE_ENDIAN)
        while (running) {
            val n = try {
                r.read(buf, 0, buf.size)
            } catch (e: Exception) {
                -1
            }
            if (!running) break
            if (n < 0) {
                post(mine) { onEnd("failed") }
                break
            }
            if (n == 0) continue
            var sum = 0.0
            bytes.clear()
            for (i in 0 until n) {
                val s = buf[i]
                bytes.putShort(s)
                sum += s.toDouble() * s.toDouble()
            }
            synchronized(out) { out.write(bytes.array(), 0, n * 2) }
            val rms = sqrt(sum / n)
            val db = if (rms < 1.0) SILENT_DB else 20.0 * log10(rms / 32768.0)
            post(mine) { onLevel(db) }
            if (synchronized(out) { out.size() }.toLong() >= limit) {
                post(mine) { onEnd("limit") }
                break
            }
        }
    }

    private fun post(mine: Int, block: () -> Unit) {
        main.post { if (mine == take && running) block() }
    }

    /** Ends the take and hands over what it recorded (empty: none). */
    fun stop(): ByteArray {
        val out = pcm
        halt()
        return synchronized(out) { out.toByteArray() }.also { pcm = ByteArrayOutputStream() }
    }

    /** Ends the take; what it recorded is dropped. */
    fun cancel() {
        halt()
        pcm = ByteArrayOutputStream()
    }

    private fun halt() {
        running = false
        take++
        val r = record
        record = null
        try {
            r?.stop() // unblocks a read in progress
        } catch (e: Exception) {
            // not recording
        }
        try {
            thread?.join(1000)
        } catch (e: InterruptedException) {
            // the loop ends on its own
        }
        thread = null
        r?.release()
        abandonFocus()
    }

    private fun requestFocus() {
        if (Build.VERSION.SDK_INT >= 26) {
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANT)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .build()
            try {
                audio.requestAudioFocus(req)
                focus = req
            } catch (e: Exception) {
                // the take goes on without it
            }
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
        }
    }

    private fun abandonFocus() {
        if (Build.VERSION.SDK_INT >= 26) {
            focus?.let {
                try {
                    audio.abandonAudioFocusRequest(it)
                } catch (e: Exception) {
                    // nothing to give back
                }
            }
            focus = null
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(null)
        }
    }

    companion object {
        const val RATE = 16000
        const val CHUNK = 960 // 60 ms
        const val SILENT_DB = -96.0
        private const val CHANNEL = AudioFormat.CHANNEL_IN_MONO
        private const val ENCODING = AudioFormat.ENCODING_PCM_16BIT
    }
}

/**
 * The `hu.csakos.delve/voice` channel of an activity that listens (the
 * assistant's surface; V3b: the app's chat composer).
 *
 * From Dart: "permission" → "granted" | "denied" (no dialog); "request" →
 * "granted" | "denied" | "blocked" (the system dialog; blocked: denied for
 * good, only the app's settings can allow it); "start" (max seconds) → null
 * or why not; "stop" → the PCM16 samples; "cancel"; "openSettings". To Dart:
 * "level" (dBFS of a 60 ms chunk), "end" ("limit" | "failed").
 */
class VoiceChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, NAME)
    private val recorder = VoiceRecorder(
        activity,
        onLevel = { channel.invokeMethod("level", it) },
        onEnd = { channel.invokeMethod("end", it) },
    )
    private var pending: MethodChannel.Result? = null

    /** The system's permission dialog is up (the surface must not close for it). */
    val asking: Boolean get() = pending != null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> result.success(if (recorder.hasPermission()) "granted" else "denied")
                "request" -> request(result)
                "start" -> {
                    val seconds = (call.arguments as? Number)?.toDouble() ?: 60.0
                    result.success(recorder.start(seconds))
                }
                "stop" -> result.success(recorder.stop())
                "cancel" -> {
                    recorder.cancel()
                    result.success(null)
                }
                "openSettings" -> result.success(openSettings())
                else -> result.notImplemented()
            }
        }
    }

    private fun request(result: MethodChannel.Result) {
        if (recorder.hasPermission()) {
            result.success("granted")
            return
        }
        if (pending != null) {
            result.success("denied")
            return
        }
        pending = result
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST)
    }

    /** The activity's onRequestPermissionsResult; true: it was this channel's. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST) return false
        val result = pending ?: return true
        pending = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        result.success(
            when {
                granted -> "granted"
                activity.shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO) -> "denied"
                else -> "blocked"
            },
        )
        return true
    }

    private fun openSettings(): Boolean = try {
        activity.startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", activity.packageName, null))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        true
    } catch (e: Exception) {
        false
    }

    /** The activity goes: a take in progress is dropped. */
    fun dispose() {
        recorder.cancel()
        try {
            pending?.success("denied")
        } catch (e: Exception) {
            // the engine is gone already
        }
        pending = null
        channel.setMethodCallHandler(null)
    }

    companion object {
        private const val NAME = "hu.csakos.delve/voice"
        private const val REQUEST = 4711
    }
}
