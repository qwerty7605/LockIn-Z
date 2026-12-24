package io.github.qwerty7605.lockin_z

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONException
import org.json.JSONObject

/**
 * The study timer widget: the part shown and the time left, counting down
 * by itself, with a button that starts or pauses the timer without opening
 * the app. The app writes the parts that run now and next with their end
 * times (see HomeWidgetRepository in Dart), so the widget moves on by
 * itself as each part ends, with the app closed. Tapping the rest opens
 * the focus view.
 */
class TimerWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        val shown = Shown.of(widgetData.getString("timer", null), now)

        val look = WidgetLook(context, widgetData)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.timer_widget).apply {
                look.card(
                    this,
                    R.id.timer_root,
                    words = listOf(R.id.timer_part, R.id.timer_clock, R.id.timer_still),
                )
                look.button(this, R.id.timer_button)
                setTextViewText(R.id.timer_part, shown.part)
                val endsAt = shown.endsAt
                if (endsAt != null) {
                    // Counts down to the end in the phone's own time.
                    val base = SystemClock.elapsedRealtime() + (endsAt - now)
                    setChronometer(R.id.timer_clock, base, null, true)
                    setChronometerCountDown(R.id.timer_clock, true)
                    setViewVisibility(R.id.timer_clock, View.VISIBLE)
                    setViewVisibility(R.id.timer_still, View.GONE)
                } else {
                    setChronometer(R.id.timer_clock, SystemClock.elapsedRealtime(), null, false)
                    setViewVisibility(R.id.timer_clock, View.GONE)
                    setTextViewText(R.id.timer_still, timeText(shown.left))
                    setViewVisibility(R.id.timer_still, View.VISIBLE)
                }
                setTextViewText(R.id.timer_button, shown.button)
                setOnClickPendingIntent(
                    R.id.timer_button,
                    HomeWidgetBackgroundIntent.getBroadcast(
                        context,
                        Uri.parse("lockinz://timer/toggle"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.timer_root,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("lockinz://focus"),
                    ),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
        redrawAt(context, shown.endsAt)
    }

    /** What the widget shows: a running part has an end, others time left. */
    private class Shown(
        val part: String,
        val endsAt: Long?,
        val left: Long,
        val button: String,
    ) {
        companion object {
            fun of(json: String?, now: Long): Shown {
                val waiting = Shown("Focus", null, 25 * 60_000L, "Start focus")
                if (json.isNullOrEmpty()) return waiting
                return try {
                    val timer = JSONObject(json)
                    val parts = timer.getJSONArray("parts")
                    for (i in 0 until parts.length()) {
                        val part = parts.getJSONObject(i)
                        val endsAt = part.getLong("e")
                        if (endsAt > now) {
                            return Shown(part.getString("l"), endsAt, endsAt - now, "Pause")
                        }
                    }
                    val then = timer.getJSONObject("then")
                    Shown(then.getString("l"), null, then.getLong("left"), then.getString("b"))
                } catch (e: JSONException) {
                    waiting
                }
            }
        }
    }

    /** [millis] as minutes and seconds, with hours when there are any. */
    private fun timeText(millis: Long): String {
        val seconds = (millis + 999) / 1000
        val hours = seconds / 3600
        val minutes = seconds / 60 % 60
        val rest = seconds % 60
        return if (hours > 0) {
            String.format("%d:%02d:%02d", hours, minutes, rest)
        } else {
            String.format("%02d:%02d", minutes, rest)
        }
    }

    /**
     * Redraws the widgets when the running part ends, so the next one shows,
     * or no more if none runs. On time if the phone allows exact alarms,
     * which the planner's reminders ask for; otherwise a little later.
     */
    private fun redrawAt(context: Context, at: Long?) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val ids = AppWidgetManager.getInstance(context)
            .getAppWidgetIds(ComponentName(context, TimerWidget::class.java))
        val intent = Intent(context, TimerWidget::class.java).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        val redraw = PendingIntent.getBroadcast(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (at == null || ids.isEmpty()) {
            alarms.cancel(redraw)
            return
        }
        // A moment after the end, so the next part has begun.
        val time = at + 500
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExact(AlarmManager.RTC, time, redraw)
        } else {
            alarms.setWindow(AlarmManager.RTC, time, 60_000L, redraw)
        }
    }
}
