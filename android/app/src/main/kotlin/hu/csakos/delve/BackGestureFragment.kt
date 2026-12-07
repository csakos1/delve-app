package hu.csakos.delve

import android.content.Context
import android.os.Build
import android.window.BackEvent
import androidx.activity.BackEventCompat
import androidx.activity.OnBackPressedCallback
import io.flutter.embedding.android.FlutterFragment

/**
 * H5a: the app's FlutterFragment with predictive back wired through.
 *
 * FlutterFragment's own back callback (Flutter 3.41.9) only knows "pressed":
 * the gesture's start, its progress and a cancel never reach the framework,
 * so no page ever followed the finger – FlutterActivity has them, but the
 * app is a FlutterFragmentActivity (the terminal's fingerprint lock needs
 * one). This fragment takes the back callback over and hands the framework
 * all four – start, progress, cancel, commit – as FlutterActivity does; the
 * rest stays as before: the callback is on while the framework takes back
 * ([setFrameworkHandlesBack]), and at the root the framework leaves the app
 * past it ([popSystemNavigator]).
 */
class BackGestureFragment : FlutterFragment() {
    /** A gesture started: its end commits it (a press without one pops). */
    private var gesture = false

    private val back = object : OnBackPressedCallback(false) {
        override fun handleOnBackStarted(backEvent: BackEventCompat) {
            val channel = flutterEngine?.backGestureChannel ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                gesture = true
                channel.startBackGesture(
                    BackEvent(
                        backEvent.touchX,
                        backEvent.touchY,
                        backEvent.progress,
                        backEvent.swipeEdge,
                    ),
                )
            }
        }

        override fun handleOnBackProgressed(backEvent: BackEventCompat) {
            if (!gesture) return
            val channel = flutterEngine?.backGestureChannel ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                channel.updateBackGestureProgress(
                    BackEvent(
                        backEvent.touchX,
                        backEvent.touchY,
                        backEvent.progress,
                        backEvent.swipeEdge,
                    ),
                )
            }
        }

        override fun handleOnBackCancelled() {
            if (!gesture) return
            gesture = false
            val channel = flutterEngine?.backGestureChannel ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                channel.cancelBackGesture()
            }
        }

        override fun handleOnBackPressed() {
            val started = gesture
            gesture = false
            val channel = flutterEngine?.backGestureChannel
            if (started &&
                channel != null &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
            ) {
                channel.commitBackGesture()
            } else {
                // a back without a gesture (an older Android, a button):
                // the framework pops a route
                this@BackGestureFragment.onBackPressed()
            }
        }
    }

    override fun onAttach(context: Context) {
        // FlutterFragment's own callback stays out: this one does its work
        arguments?.putBoolean(ARG_SHOULD_AUTOMATICALLY_HANDLE_ON_BACK_PRESSED, false)
        super.onAttach(context)
        requireActivity().onBackPressedDispatcher.addCallback(this, back)
    }

    /** The framework takes back (a route to pop) or leaves it to Android. */
    override fun setFrameworkHandlesBack(frameworkHandlesBack: Boolean) {
        back.isEnabled = frameworkHandlesBack
    }

    override fun getBackCallbackState(): Boolean = back.isEnabled

    /**
     * The framework leaves the app (at the root): the dispatcher's next
     * callback (none: the activity finishes) – past this one, which would
     * hand it straight back.
     */
    override fun popSystemNavigator(): Boolean {
        val activity = activity ?: return false
        val enabled = back.isEnabled
        back.isEnabled = false
        activity.onBackPressedDispatcher.onBackPressed()
        back.isEnabled = enabled
        return true
    }
}
