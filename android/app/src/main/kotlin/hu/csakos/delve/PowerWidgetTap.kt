package hu.csakos.delve

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkManager
import dev.fluttercommunity.workmanager.BackgroundWorker
import dev.fluttercommunity.workmanager.buildTaskInputData

/**
 * A tap on the home-screen tile (W2d-fix). The tap's Uri (`delve://power/…`)
 * and when it came go to Dart as one workmanager task (`delve.power.tap`,
 * lib/app/power_widget.dart `powerWidgetWork`): the same worker that runs the
 * 15-minute check, which keeps the process until Dart says it is done – a
 * countdown and a power-off finish even with the app closed. Each tap is its
 * own work, never chained to an earlier one: a tap that failed cannot stop
 * the next. Expedited where Android has expedited jobs (12+).
 */
class PowerWidgetTap : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val uri = intent.data?.toString() ?: return
        val data = buildTaskInputData(
            TASK,
            mapOf("uri" to uri, "at" to System.currentTimeMillis()),
            null,
            null,
        )
        val request = OneTimeWorkRequestBuilder<BackgroundWorker>()
            .setInputData(data)
            .addTag(TASK)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                }
            }
            .build()
        WorkManager.getInstance(context.applicationContext).enqueue(request)
    }

    companion object {
        /** The Dart task; `powerWidgetWork` tells it from the checks. */
        const val TASK = "delve.power.tap"
        private const val ACTION = "hu.csakos.delve.action.POWER_TAP"

        /** The tile's tap: this receiver, with the tap's Uri. */
        fun pendingIntent(context: Context, uri: Uri): PendingIntent {
            val intent = Intent(context, PowerWidgetTap::class.java)
                .setAction(ACTION)
                .setData(uri)
            return PendingIntent.getBroadcast(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}
