package hu.csakos.delve

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.service.voice.VoiceInteractionService
import android.service.voice.VoiceInteractionSession
import android.service.voice.VoiceInteractionSessionService
import android.speech.RecognitionService
import android.speech.RecognitionService.Callback
import android.speech.SpeechRecognizer

/**
 * The assistant (V): with this service Delve is listed under Settings →
 * Default digital assistant app, and holding the power button calls it. The
 * system keeps it bound while Delve is the default assistant.
 */
class DelveInteractionService : VoiceInteractionService()

class DelveSessionService : VoiceInteractionSessionService() {
    override fun onNewSession(args: Bundle?): VoiceInteractionSession = DelveSession(this)
}

/**
 * One call of the assistant: no window of its own – it starts
 * AssistActivity at once, which draws the surface over the app on screen.
 * The session lives until that activity goes (AssistActivity finishes it).
 * The screen's text and screenshot the system hands over are not used yet
 * (V1b).
 */
class DelveSession(context: Context) : VoiceInteractionSession(context) {
    override fun onCreate() {
        super.onCreate()
        current = this
    }

    override fun onPrepareShow(args: Bundle?, showFlags: Int) {
        super.onPrepareShow(args, showFlags)
        // the surface is an activity of its own
        if (Build.VERSION.SDK_INT >= 26) setUiEnabled(false)
    }

    override fun onShow(args: Bundle?, showFlags: Int) {
        super.onShow(args, showFlags)
        current = this
        // no window animation: the system's task opening would slide the
        // whole surface up from the bottom; Flutter draws the opening
        val intent = Intent(context, AssistActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION)
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                startAssistantActivity(intent)
            } else {
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
        } catch (e: Exception) {
            // nothing to show it with: the call ends
            finish()
        }
    }

    override fun onDestroy() {
        if (current === this) current = null
        super.onDestroy()
    }

    companion object {
        /** The session of the latest call (AssistActivity finishes it when it goes). */
        @Volatile
        var current: DelveSession? = null
    }
}

/**
 * Every VoiceInteractionService must name a recognizer. Delve's speech
 * comes later (V3); until then this one answers busy. Being the assistant
 * does not make it the system's recognizer on the Pixel (V0: the default
 * stayed Google's), so nothing else calls it.
 */
class DelveRecognitionService : RecognitionService() {
    override fun onStartListening(recognizerIntent: Intent?, listener: Callback?) {
        try {
            listener?.error(SpeechRecognizer.ERROR_RECOGNIZER_BUSY)
        } catch (e: Exception) {
            // the caller is gone
        }
    }

    override fun onCancel(listener: Callback?) {}

    override fun onStopListening(listener: Callback?) {}
}
