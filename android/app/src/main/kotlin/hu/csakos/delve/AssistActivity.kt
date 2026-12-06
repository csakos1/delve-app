package hu.csakos.delve

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The assistant's surface (V): a translucent, full-screen Flutter activity
 * that DelveSession starts over the app on screen. Its own engine runs the
 * app with `--assist` (lib/assist/); Flutter draws the scrim and everything
 * on it, so Android's window transitions are off both ways (opening: the
 * intent's FLAG_ACTIVITY_NO_ANIMATION, see DelveSession – a new task's
 * transition ignores overrideActivityTransition).
 *
 * The channel (CHANNEL): "close" – the surface has finished its closing
 * motion; "open" (a chat id or null) – Continue in Delve: MainActivity
 * opens it, the surface goes; "screen" – what this call saw of the screen
 * (ScreenCapture: the app, its text, the screenshot, Delve's switch), once
 * the system has handed it over. To Dart: "show" – the assistant was called
 * again while the surface is up; "displayed" (the screen's rotation, 0–3)
 * – the window shows Flutter's first frame, the opening motion starts (it
 * would run unseen before) from where the power button is.
 *
 * The same engine also gets VoiceChannel (the microphone, V3),
 * SpeechChannel (reading answers aloud, V3c) and AssistantChannel
 * (Settings → Assistant's switches: Listen when opened, Send what I said,
 * Read answers aloud), and HapticsChannel (the app's haptic recipes, H0).
 */
class AssistActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var voice: VoiceChannel? = null
    private var speech: SpeechChannel? = null
    private var switches: MethodChannel? = null
    private var haptics: MethodChannel? = null

    /** The call this surface belongs to (finished when the surface goes). */
    private var session: DelveSession? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        session = DelveSession.current
        super.onCreate(savedInstanceState)
        noTransition(opening = true)
    }

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun getDartEntrypointArgs(): List<String> = listOf("--assist")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "close" -> {
                        result.success(null)
                        close()
                    }
                    "open" -> {
                        result.success(null)
                        openDelve(call.arguments as? String)
                    }
                    "screen" -> {
                        val s = session
                        if (s == null) result.success(null) else s.screen.whenReady { result.success(it) }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        voice = VoiceChannel(this, messenger)
        speech = SpeechChannel(this, messenger)
        switches = AssistantChannel.attach(this, messenger)
        haptics = HapticsChannel.attach(this, messenger)
    }

    /**
     * The first frame is on screen (again after a picker: Dart ignores
     * that), with how the screen is turned – the opening starts from the
     * power button.
     */
    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        OpeningTimes.displayed(this)
        channel?.invokeMethod("displayed", rotation())
    }

    /** Surface.ROTATION_0 … ROTATION_270 as 0–3. */
    @Suppress("DEPRECATION")
    private fun rotation(): Int = try {
        if (Build.VERSION.SDK_INT >= 30) display?.rotation ?: 0 else windowManager.defaultDisplay.rotation
    } catch (e: Exception) {
        0
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        voice?.dispose()
        voice = null
        speech?.dispose()
        speech = null
        switches?.setMethodCallHandler(null)
        switches = null
        haptics?.setMethodCallHandler(null)
        haptics = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** Called again while the surface is up (singleTask): a new call. */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        session = DelveSession.current
        channel?.invokeMethod("show", null)
    }

    /** Home or Recents: the surface goes (a picker opened from it does not count). */
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // the microphone's permission dialog is not the user leaving
        if (voice?.asking == true) return
        close()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (voice?.onPermissionResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        // a take in progress and an answer being read end with the surface
        voice?.dispose()
        voice = null
        speech?.dispose()
        speech = null
        // the call is over with its surface; a newer call keeps its own
        if (!isChangingConfigurations) {
            val s = session
            if (s != null && DelveSession.current === s) {
                try {
                    s.finish()
                } catch (e: Exception) {
                    // already gone
                }
            }
        }
        super.onDestroy()
    }

    private fun close() {
        finish()
        noTransition(opening = false)
    }

    private fun openDelve(chatId: String?) {
        val intent = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (chatId != null) intent.putExtra(MainActivity.EXTRA_OPEN_CHAT, chatId)
        try {
            startActivity(intent)
        } catch (e: Exception) {
            // the app could not be started: the surface still goes
        }
        close()
    }

    /** Flutter draws the motion; the window appears and goes at once. */
    private fun noTransition(opening: Boolean) {
        if (Build.VERSION.SDK_INT >= 34) {
            overrideActivityTransition(
                if (opening) Activity.OVERRIDE_TRANSITION_OPEN else Activity.OVERRIDE_TRANSITION_CLOSE,
                0,
                0,
            )
        } else {
            @Suppress("DEPRECATION")
            overridePendingTransition(0, 0)
        }
    }

    companion object {
        private const val CHANNEL = "hu.csakos.delve/assist"
    }
}
