package io.github.qwerty7605.lockin_z

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.text.format.DateFormat
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * The home screen widget: today's planner entries and study time. The app
 * writes each of the next days under its date (see HomeScreenWidget in
 * Dart), so the widget is right after midnight without the app.
 */
class TodayWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = Date()
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(now)
        val title = SimpleDateFormat("EEEE, MMM d", Locale.getDefault()).format(now)
        val plan = planText(context, widgetData.getString("plan_$day", null))
        val minutes = widgetData.getInt("study_$day", 0)
        // Flutter stores small numbers as an Int, such as the 0 for no session,
        // and getLong stops the app on one.
        val endsAt = (widgetData.all["focus_ends"] as? Number)?.toLong() ?: 0L

        val study = when {
            endsAt > now.time ->
                "Focusing until " + DateFormat.getTimeFormat(context).format(Date(endsAt))
            minutes >= 60 -> "Studied ${minutes / 60} h ${minutes % 60} min today"
            else -> "Studied $minutes min today"
        }

        val look = WidgetLook(context, widgetData)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.today_widget).apply {
                look.card(
                    this,
                    R.id.widget_root,
                    words = listOf(R.id.widget_title, R.id.widget_plan),
                    quiet = listOf(R.id.widget_study),
                )
                setTextViewText(R.id.widget_title, title)
                setTextViewText(
                    R.id.widget_plan,
                    plan.ifEmpty { "Nothing planned today" },
                )
                setTextViewText(R.id.widget_study, study)
                setViewVisibility(R.id.widget_study, View.VISIBLE)
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /** One line an entry, its time in the phone's clock style. */
    private fun planText(context: Context, json: String?): String {
        if (json.isNullOrEmpty()) return ""
        val entries = try {
            JSONArray(json)
        } catch (e: org.json.JSONException) {
            return ""
        }
        val format = DateFormat.getTimeFormat(context)
        val lines = mutableListOf<String>()
        for (i in 0 until entries.length()) {
            val entry = entries.getJSONObject(i)
            val minutes = entry.optInt("m", -1)
            val text = entry.optString("t")
            lines += if (minutes < 0) {
                text
            } else {
                val time = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, minutes / 60)
                    set(Calendar.MINUTE, minutes % 60)
                }
                format.format(time.time) + "  " + text
            }
        }
        return lines.joinToString("\n")
    }
}
