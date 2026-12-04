package hu.csakos.delve

import android.content.Context
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.VibratorManager
import android.provider.Settings
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The opening's times (12-04): how long after the power button's long
 * press the system called the assistant, how long after that the surface's
 * first frame came, and what the phone's buzz is made of (Android's
 * assistant-button buzz: a quiet rise, 50 ms, a tick) – to set the moment
 * the opening's disc jumps (DelveAssistant.openAppear) to the buzz's sharp
 * end. The last call's line is kept in AssistPrefs and shown in Settings →
 * Assistant (no adb here).
 */
object OpeningTimes {
    private var shownAt = 0L
    private var keyAt = -1L
    private var type = -1
    private var keys = ""

    /** DelveSession.onShow: the system has called the assistant. */
    fun shown(args: Bundle?) {
        shownAt = SystemClock.uptimeMillis()
        keyAt = try {
            // PhoneWindowManager's event time (Intent.EXTRA_TIME)
            args?.getLong("android.intent.extra.TIME", -1L) ?: -1L
        } catch (e: Exception) {
            -1L
        }
        type = try {
            args?.getInt("invocation_type", -1) ?: -1
        } catch (e: Exception) {
            -1
        }
        keys = args?.keySet()?.sorted()?.joinToString(",") ?: "-"
    }

    /** AssistActivity: its first frame is on screen (the first one after a call counts). */
    fun displayed(context: Context) {
        val shown = shownAt
        if (shown == 0L) return
        shownAt = 0L
        val frame = SystemClock.uptimeMillis() - shown
        val key = if (keyAt > 0) "${shown - keyAt} ms" else "?"
        val hold = try {
            Settings.Global.getLong(context.contentResolver, "power_button_long_press_duration_ms", -1L)
        } catch (e: Exception) {
            -1L
        }
        val (rise, tick) = buzz(context)
        val time = SimpleDateFormat("HH:mm:ss", Locale.ROOT).format(Date())
        AssistPrefs.setLastOpening(
            context,
            "$time · type $type · key→show $key · show→frame $frame ms · " +
                "hold $hold ms · rise $rise ms · tick $tick ms · args $keys",
        )
    }

    /** The buzz's quiet rise and its tick, ms (-1: not known). */
    private fun buzz(context: Context): Pair<Int, Int> {
        if (Build.VERSION.SDK_INT < 31) return -1 to -1
        return try {
            val vibrator = context.getSystemService(VibratorManager::class.java)?.defaultVibrator
                ?: return -1 to -1
            val d = vibrator.getPrimitiveDurations(
                VibrationEffect.Composition.PRIMITIVE_QUICK_RISE,
                VibrationEffect.Composition.PRIMITIVE_TICK,
            )
            d[0] to d[1]
        } catch (e: Exception) {
            -1 to -1
        }
    }
}
