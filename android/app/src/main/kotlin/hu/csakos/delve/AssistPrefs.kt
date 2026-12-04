package hu.csakos.delve

import android.app.Activity
import android.app.role.RoleManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The assistant's switches (V1b, Settings → Assistant). Kept here rather
 * than in the app's database: the assistant's surface runs an engine of its
 * own with a database in memory (it reads these through AssistantChannel
 * too), and DelveSession reads "Let Delve see the screen" before any Flutter
 * runs. Listen when opened and Send what I said act from V3a, Read answers
 * aloud from V3c.
 */
object AssistPrefs {
    const val SEE_SCREEN = "seeScreen"
    const val SCREENSHOT = "screenshot" // when attached: text and screenshot (else text only)
    const val LISTEN = "listenWhenOpened"
    const val SEND_SPOKEN = "sendWhatISaid"
    const val READ_ALOUD = "readAloud"

    private const val FILE = "assistant"

    /** The design's defaults (28P-k). */
    private val DEFAULTS = linkedMapOf(
        SEE_SCREEN to true,
        SCREENSHOT to true,
        LISTEN to false,
        SEND_SPOKEN to true,
        READ_ALOUD to true,
    )

    /** The last opening's times (OpeningTimes), for Settings → Assistant. */
    private const val LAST_OPENING = "lastOpening"

    fun lastOpening(context: Context): String? = prefs(context).getString(LAST_OPENING, null)

    fun setLastOpening(context: Context, line: String) {
        prefs(context).edit().putString(LAST_OPENING, line).apply()
    }

    fun get(context: Context, key: String): Boolean =
        prefs(context).getBoolean(key, DEFAULTS[key] ?: false)

    fun all(context: Context): Map<String, Boolean> =
        DEFAULTS.keys.associateWith { get(context, it) }

    /** False: no such switch. */
    fun set(context: Context, key: String, on: Boolean): Boolean {
        if (key !in DEFAULTS) return false
        prefs(context).edit().putBoolean(key, on).apply()
        return true
    }

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)
}

/**
 * MainActivity's seventh channel (V1b): Settings → Assistant – whether Delve
 * is the default digital assistant, the system page that makes it one (the
 * role cannot be asked for with a dialog), and AssistPrefs.
 */
object AssistantChannel {
    private const val NAME = "hu.csakos.delve/assistant"

    fun attach(activity: Activity, messenger: BinaryMessenger): MethodChannel =
        MethodChannel(messenger, NAME).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "state" -> result.success(state(activity))
                    "set" -> {
                        val key = call.argument<String>("key")
                        val on = call.argument<Boolean>("on")
                        if (key == null || on == null || !AssistPrefs.set(activity, key, on)) {
                            result.error("args", "key and on", null)
                        } else {
                            result.success(state(activity))
                        }
                    }
                    "openSystem" -> result.success(openSystem(activity))
                    else -> result.notImplemented()
                }
            }
        }

    private fun state(context: Context): Map<String, Any?> {
        val map = HashMap<String, Any?>(AssistPrefs.all(context))
        map["isDefault"] = isDefault(context)
        map["lastOpening"] = AssistPrefs.lastOpening(context)
        return map
    }

    /** null: it cannot be told. */
    private fun isDefault(context: Context): Boolean? = try {
        if (Build.VERSION.SDK_INT >= 29) {
            val roles = context.getSystemService(RoleManager::class.java)
            roles?.isRoleHeld(RoleManager.ROLE_ASSISTANT)
        } else {
            val assistant = Settings.Secure.getString(context.contentResolver, "assistant")
            assistant != null &&
                ComponentName.unflattenFromString(assistant)?.packageName == context.packageName
        }
    } catch (e: Exception) {
        null
    }

    /** The system's digital assistant page (else Default apps); false: neither opened. */
    private fun openSystem(activity: Activity): Boolean {
        for (action in listOf(
            Settings.ACTION_VOICE_INPUT_SETTINGS,
            Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS,
        )) {
            try {
                activity.startActivity(Intent(action))
                return true
            } catch (e: ActivityNotFoundException) {
                // the next one
            } catch (e: SecurityException) {
                // the next one
            }
        }
        return false
    }
}
