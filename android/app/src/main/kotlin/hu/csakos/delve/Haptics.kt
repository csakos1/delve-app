package hu.csakos.delve

import android.annotation.TargetApi
import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.SystemClock
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The haptics channel (H0, Ákos 12-06): Dart sends a recipe as a list of
 * composition steps – a primitive, its strength 0–1 and the pause before it –
 * and this plays it on the phone's actuator, as touch feedback (the system's
 * "Touch feedback" switch and strength apply). Where a primitive is missing
 * it falls back to the nearest predefined effect. It also reports what the
 * phone can do, for the Haptics lab, and stops what is playing (a long
 * press let go before it fired).
 *
 * Attached to MainActivity's engine and to the assistant's.
 */
object HapticsChannel {
    private const val NAME = "hu.csakos.delve/haptics"

    fun attach(activity: Activity, messenger: BinaryMessenger): MethodChannel =
        MethodChannel(messenger, NAME).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        val steps = call.argument<List<Map<String, Any>>>("steps")
                        if (steps == null) {
                            result.error("args", "steps", null)
                        } else {
                            val start = SystemClock.elapsedRealtimeNanos()
                            val played = play(activity, steps)
                            // how long this side took, for the lab's latency test
                            val micros = (SystemClock.elapsedRealtimeNanos() - start) / 1000
                            result.success(mapOf("played" to played, "micros" to micros))
                        }
                    }
                    "cancel" -> result.success(cancel(activity))
                    "capabilities" -> result.success(capabilities(activity))
                    else -> result.notImplemented()
                }
            }
        }

    /** The primitives by the names Dart uses; null below the API that has it. */
    private fun primitive(name: String): Int? = when (name) {
        "click" -> VibrationEffect.Composition.PRIMITIVE_CLICK
        "tick" -> VibrationEffect.Composition.PRIMITIVE_TICK
        "quickRise" -> VibrationEffect.Composition.PRIMITIVE_QUICK_RISE
        "slowRise" -> VibrationEffect.Composition.PRIMITIVE_SLOW_RISE
        "quickFall" -> VibrationEffect.Composition.PRIMITIVE_QUICK_FALL
        "lowTick" -> if (Build.VERSION.SDK_INT >= 31) VibrationEffect.Composition.PRIMITIVE_LOW_TICK else null
        "thud" -> if (Build.VERSION.SDK_INT >= 31) VibrationEffect.Composition.PRIMITIVE_THUD else null
        "spin" -> if (Build.VERSION.SDK_INT >= 31) VibrationEffect.Composition.PRIMITIVE_SPIN else null
        else -> null
    }

    private val names = listOf("click", "tick", "lowTick", "quickRise", "slowRise", "quickFall", "thud", "spin")

    /** The nearest predefined effect, where the composition cannot play. */
    private fun predefined(name: String): Int = when (name) {
        "thud" -> VibrationEffect.EFFECT_HEAVY_CLICK
        "click", "quickRise", "slowRise" -> VibrationEffect.EFFECT_CLICK
        else -> VibrationEffect.EFFECT_TICK
    }

    private fun vibrator(context: Context): Vibrator? =
        if (Build.VERSION.SDK_INT >= 31) {
            context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }

    /** Plays [steps]; false when nothing could be played. */
    private fun play(context: Context, steps: List<Map<String, Any>>): Boolean {
        // VibrationEffect is API 26
        if (Build.VERSION.SDK_INT < 26) return false
        val v = vibrator(context) ?: return false
        if (!v.hasVibrator() || steps.isEmpty()) return false
        val parsed = steps.map {
            Triple(
                it["p"] as? String ?: "tick",
                ((it["s"] as? Number)?.toFloat() ?: 0f).coerceIn(0f, 1f),
                ((it["d"] as? Number)?.toInt() ?: 0).coerceIn(0, 1000),
            )
        }.filter { it.second > 0f }
        if (parsed.isEmpty()) return false
        val effect = compose(v, parsed) ?: fallback(parsed.first().first) ?: return false
        vibrate(v, effect)
        return true
    }

    /** Stops what this app's vibration is playing; false without a vibrator. */
    private fun cancel(context: Context): Boolean {
        val v = vibrator(context) ?: return false
        if (!v.hasVibrator()) return false
        v.cancel()
        return true
    }

    @TargetApi(26)
    private fun compose(v: Vibrator, steps: List<Triple<String, Float, Int>>): VibrationEffect? {
        if (Build.VERSION.SDK_INT < 30) return null
        val ids = steps.map { primitive(it.first) ?: return null }
        if (!v.areAllPrimitivesSupported(*ids.toIntArray())) return null
        val c = VibrationEffect.startComposition()
        steps.forEachIndexed { i, (_, scale, delay) -> c.addPrimitive(ids[i], scale, delay) }
        return c.compose()
    }

    @TargetApi(26)
    private fun fallback(name: String): VibrationEffect? =
        if (Build.VERSION.SDK_INT >= 29) {
            VibrationEffect.createPredefined(predefined(name))
        } else {
            VibrationEffect.createOneShot(if (name == "thud") 30L else 12L, VibrationEffect.DEFAULT_AMPLITUDE)
        }

    @TargetApi(26)
    private fun vibrate(v: Vibrator, effect: VibrationEffect) {
        if (Build.VERSION.SDK_INT >= 33) {
            v.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
        } else {
            @Suppress("DEPRECATION")
            v.vibrate(
                effect,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
        }
    }

    /** What this phone can do (the lab's Device section). */
    private fun capabilities(context: Context): Map<String, Any?> {
        val v = vibrator(context)
        val map = HashMap<String, Any?>()
        map["sdk"] = Build.VERSION.SDK_INT
        map["model"] = Build.MODEL
        map["hasVibrator"] = v?.hasVibrator() == true
        map["amplitudeControl"] = v?.hasAmplitudeControl() == true
        map["touchFeedback"] = try {
            Settings.System.getInt(context.contentResolver, Settings.System.HAPTIC_FEEDBACK_ENABLED) == 1
        } catch (_: Exception) {
            null
        }
        if (v != null && Build.VERSION.SDK_INT >= 30) {
            val supported = HashMap<String, Boolean>()
            for (n in names) {
                val id = primitive(n)
                supported[n] = id != null && v.areAllPrimitivesSupported(id)
            }
            map["primitives"] = supported
        }
        if (v != null && Build.VERSION.SDK_INT >= 31) {
            val durations = HashMap<String, Int>()
            for (n in names) {
                val id = primitive(n) ?: continue
                durations[n] = v.getPrimitiveDurations(id)[0]
            }
            map["durations"] = durations
            map["resonantHz"] = v.resonantFrequency.takeIf { !it.isNaN() }?.toDouble()
            map["qFactor"] = v.qFactor.takeIf { !it.isNaN() }?.toDouble()
        }
        // Android 16's envelope effects (BasicEnvelopeBuilder): only asked
        // here, by name, so the build does not need API 36 to compile
        map["envelope"] = if (v != null && Build.VERSION.SDK_INT >= 36) {
            try {
                Vibrator::class.java.getMethod("areEnvelopeEffectsSupported").invoke(v) as? Boolean
            } catch (_: Exception) {
                null
            }
        } else {
            false
        }
        return map
    }
}
