package hu.csakos.delve

import android.app.assist.AssistContent
import android.app.assist.AssistStructure
import android.content.Context
import android.graphics.Bitmap
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.voice.VoiceInteractionSession
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * What one call of the assistant saw of the screen (V1b): the text of the
 * app on screen (ScreenText), the app's name, the page's address when it is
 * surely the page shown, and the screenshot – 1024 px on the longer side,
 * JPEG. In memory only; a new call or the end of this one drops it.
 *
 * The system hands the two over just after onShow (V0: +8–26 ms), before
 * the surface's first frame; the surface asks for them then ([whenReady])
 * and waits at most WAIT_MS for what is still missing. Nothing is read when
 * Delve's own "Let Delve see the screen" is off, or what the system's
 * switches (Use text from screen, Use screenshot) left out of the call's
 * show flags.
 *
 * The session's callbacks and every method here run on the main thread;
 * the reading and the JPEG on a worker.
 */
class ScreenCapture(context: Context, showFlags: Int) {
    private val app = context.applicationContext
    private val allowed = AssistPrefs.get(app, AssistPrefs.SEE_SCREEN)
    private val withText = (showFlags and VoiceInteractionSession.SHOW_WITH_ASSIST) != 0
    private val withShot = (showFlags and VoiceInteractionSession.SHOW_WITH_SCREENSHOT) != 0

    private var textDone = !allowed || !withText
    private var shotDone = !allowed || !withShot
    private var textReading = false
    private var shotReading = false
    private var dropped = false

    // the assist data of a call with more than one window: the focused one
    private var received = 0
    private var chosen: Pair<AssistStructure?, AssistContent?>? = null
    private var chosenFocused = false

    private var pkg: String? = null
    private var label: String? = null
    private var text = ""
    private var truncated = false
    private var url: String? = null
    private var jpeg: ByteArray? = null

    private val waiting = mutableListOf<(Map<String, Any?>) -> Unit>()

    /** onHandleAssist: [index] of [count] windows. */
    fun onAssist(
        structure: AssistStructure?,
        content: AssistContent?,
        index: Int,
        count: Int,
        focused: Boolean,
    ) {
        if (textDone || textReading || dropped) return
        received++
        if (chosen == null || (focused && !chosenFocused) || (index == 0 && !chosenFocused)) {
            chosen = structure to content
            chosenFocused = focused
        }
        if (received < max(1, count)) return
        textReading = true
        val (s, c) = chosen!!
        work.execute {
            val read = try {
                read(s, c)
            } catch (e: Exception) {
                null
            }
            main.post {
                if (!dropped && read != null) {
                    pkg = read.pkg
                    label = read.label
                    text = read.text
                    truncated = read.truncated
                    url = read.url
                }
                textDone = true
                flush()
            }
        }
    }

    /** onAssistStructureFailure: no text this time. */
    fun onAssistFailed() {
        if (textDone || textReading) return
        textDone = true
        flush()
    }

    /** onHandleScreenshot: null when the window is secure or the switch is off. */
    fun onScreenshot(bitmap: Bitmap?) {
        if (shotDone || shotReading || dropped) return
        if (bitmap == null) {
            shotDone = true
            flush()
            return
        }
        shotReading = true
        work.execute {
            val bytes = try {
                jpegOf(bitmap)
            } catch (e: Throwable) {
                null
            }
            main.post {
                if (!dropped) jpeg = bytes
                shotDone = true
                flush()
            }
        }
    }

    /** Answers [done] once both have come, or after WAIT_MS with what has. */
    fun whenReady(done: (Map<String, Any?>) -> Unit) {
        if (textDone && shotDone) {
            done(toMap())
            return
        }
        waiting.add(done)
        main.postDelayed({ if (waiting.remove(done)) done(toMap()) }, WAIT_MS)
    }

    /** The call is over (or a new one began): what it saw is let go. */
    fun drop() {
        dropped = true
        val left = waiting.toList()
        waiting.clear()
        pkg = null
        label = null
        text = ""
        url = null
        jpeg = null
        for (done in left) done(toMap())
    }

    private fun flush() {
        if (!textDone || !shotDone || waiting.isEmpty()) return
        val all = waiting.toList()
        waiting.clear()
        for (done in all) done(toMap())
    }

    /** What the surface gets (`hu.csakos.delve/assist` → "screen"). */
    private fun toMap(): Map<String, Any?> = hashMapOf(
        "state" to when {
            !allowed -> "off"
            !withText && !withShot -> "systemOff"
            text.isEmpty() && jpeg == null -> "blocked"
            else -> "ok"
        },
        "package" to pkg,
        "app" to label,
        "url" to url,
        "text" to text,
        "truncated" to truncated,
        "jpeg" to jpeg,
        "screenshot" to AssistPrefs.get(app, AssistPrefs.SCREENSHOT),
    )

    private class Read(
        val pkg: String?,
        val label: String?,
        val text: String,
        val truncated: Boolean,
        val url: String?,
    )

    private fun read(structure: AssistStructure?, content: AssistContent?): Read {
        val pkg = structure?.activityComponent?.packageName
        val scan = structure?.let { ScreenText.scan(it) }
        val uri = content?.webUri
        val host = uri?.host
        val url = if (host != null && scan != null && ScreenText.sameSite(scan.domains, host)) {
            uri.toString()
        } else {
            null
        }
        return Read(
            pkg = pkg,
            label = pkg?.let { labelOf(it) },
            text = scan?.text ?: "",
            truncated = scan?.truncated ?: false,
            url = url,
        )
    }

    private fun labelOf(pkg: String): String? = try {
        val pm = app.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString().takeIf { it.isNotBlank() }
    } catch (e: Exception) {
        null
    }

    private fun jpegOf(source: Bitmap): ByteArray {
        val soft = if (Build.VERSION.SDK_INT >= 26 && source.config == Bitmap.Config.HARDWARE) {
            source.copy(Bitmap.Config.ARGB_8888, false)
        } else {
            source
        }
        val long = max(soft.width, soft.height)
        val scaled = if (long > LONG_SIDE) {
            val k = LONG_SIDE.toFloat() / long
            Bitmap.createScaledBitmap(
                soft,
                max(1, (soft.width * k).roundToInt()),
                max(1, (soft.height * k).roundToInt()),
                true,
            )
        } else {
            soft
        }
        val out = ByteArrayOutputStream()
        scaled.compress(Bitmap.CompressFormat.JPEG, QUALITY, out)
        if (scaled !== soft) scaled.recycle()
        if (soft !== source) soft.recycle()
        return out.toByteArray()
    }

    companion object {
        /** The screenshot's longer side (~470 tokens, ~4 s for the CPU's vision). */
        const val LONG_SIDE = 1024
        private const val QUALITY = 85

        /** The surface waits this long for what the system has not handed over. */
        private const val WAIT_MS = 1000L

        private val main = Handler(Looper.getMainLooper())
        private val work = Executors.newSingleThreadExecutor()
    }
}
