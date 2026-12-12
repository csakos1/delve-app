package hu.csakos.delve

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONException
import org.json.JSONObject

/**
 * The home-screen widget (W2d), 1×1 (Components → Power components (39),
 * "Power tile"). Dart (lib/app/power_widget.dart) works out the tile and
 * saves it as one JSON value, `power.tile` (kind, label, desc, tap, since,
 * small); this only draws it. One layout, the states swapped; nothing moves.
 * A tap is a Uri: `delve://power/…` runs Dart in a background isolate
 * through home_widget's receiver, `delve://open/…` opens the app on a page.
 */
class PowerWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val tile = Tile.read(context, widgetData)
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, tile.views(context))
        }
    }

    private class Tile(
        val kind: String,
        val label: String,
        val desc: String,
        val tap: String,
        val since: Long,
        val small: Boolean,
    ) {
        fun views(context: Context): RemoteViews {
            val v = RemoteViews(context.packageName, R.layout.widget_power_1x1)
            val root = android.R.id.background
            v.setInt(
                root,
                "setBackgroundResource",
                when (kind) {
                    "turnOn" -> R.drawable.widget_power_bg_on
                    "armed" -> R.drawable.widget_power_bg_armed
                    else -> R.drawable.widget_power_bg
                },
            )
            v.setViewVisibility(R.id.widget_power_big, shown(!small))
            v.setViewVisibility(R.id.widget_power_small, shown(small))

            // a ring while it starts, shuts down or is checked; else the icon
            val ring = when (kind) {
                "starting" -> R.id.widget_power_ring_signal
                "shuttingDown", "checking" ->
                    if (small) R.id.widget_power_ring_small else R.id.widget_power_ring
                else -> 0
            }
            for (id in RINGS) v.setViewVisibility(id, shown(id == ring))
            val icon = if (small) R.id.widget_power_icon_small else R.id.widget_power_icon
            v.setViewVisibility(icon, shown(ring == 0))
            if (ring == 0) {
                v.setImageViewResource(
                    icon,
                    when (kind) {
                        "notAnswering" -> R.drawable.ic_widget_error
                        "unknown" -> R.drawable.ic_widget_cloud_off
                        else -> R.drawable.ic_widget_power
                    },
                )
                v.setInt(icon, "setColorFilter", context.getColor(iconColor()))
            }

            // the label, or the time since it started (a Chronometer: it
            // counts without updates)
            val counts = kind == "starting" && since > 0 && !small
            v.setViewVisibility(R.id.widget_power_chrono, shown(counts))
            v.setViewVisibility(R.id.widget_power_label, shown(!counts && !small))
            if (counts) {
                val base = SystemClock.elapsedRealtime() - (System.currentTimeMillis() - since)
                v.setChronometer(R.id.widget_power_chrono, base, null, true)
            } else {
                v.setChronometer(R.id.widget_power_chrono, SystemClock.elapsedRealtime(), null, false)
                val text = if (small) R.id.widget_power_label_small else R.id.widget_power_label
                v.setTextViewText(text, label)
                v.setTextColor(text, context.getColor(labelColor()))
            }

            // only the tile that reads "Off" says the state with a dot
            v.setViewVisibility(R.id.widget_power_dot, shown(kind == "turnOff"))
            v.setContentDescription(root, desc)
            if (tap.isNotEmpty()) {
                val uri = Uri.parse(tap)
                val intent = if (uri.host == "open") {
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, uri)
                } else {
                    HomeWidgetBackgroundIntent.getBroadcast(context, uri)
                }
                v.setOnClickPendingIntent(root, intent)
            }
            return v
        }

        private fun iconColor(): Int = when (kind) {
            "turnOn" -> R.color.widget_power_on_k1
            "armed" -> R.color.widget_power_on_alert
            "notAnswering" -> R.color.widget_power_warn
            "wakeFailed" -> R.color.widget_power_alert
            else -> R.color.widget_power_muted
        }

        private fun labelColor(): Int = when (kind) {
            "turnOn" -> R.color.widget_power_on_k1
            "armed" -> R.color.widget_power_on_alert
            "notAnswering" -> R.color.widget_power_warn
            "wakeFailed" -> R.color.widget_power_alert
            else -> R.color.widget_power_text
        }

        companion object {
            private const val KEY = "power.tile"
            private const val CHECK = "delve://power/check"
            private val RINGS = intArrayOf(
                R.id.widget_power_ring_signal,
                R.id.widget_power_ring,
                R.id.widget_power_ring_small,
            )

            private fun shown(yes: Boolean) = if (yes) View.VISIBLE else View.GONE

            /** The tile Dart saved; "Check" before it has saved one. */
            fun read(context: Context, data: SharedPreferences): Tile {
                val json = try {
                    data.getString(KEY, null)?.let { JSONObject(it) }
                } catch (e: JSONException) {
                    null
                } catch (e: ClassCastException) {
                    null
                }
                if (json == null) {
                    return Tile(
                        kind = "unknown",
                        label = context.getString(R.string.widget_power_check),
                        desc = context.getString(R.string.widget_power_check_desc),
                        tap = CHECK,
                        since = 0L,
                        small = false,
                    )
                }
                return Tile(
                    kind = json.optString("kind", "unknown"),
                    label = json.optString("label", ""),
                    desc = json.optString("desc", ""),
                    tap = json.optString("tap", ""),
                    since = json.optLong("since", 0L),
                    small = json.optBoolean("small", false),
                )
            }
        }
    }
}
