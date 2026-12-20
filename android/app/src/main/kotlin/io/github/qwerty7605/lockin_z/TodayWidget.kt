package io.github.qwerty7605.lockin_z

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.text.format.DateFormat
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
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
        val plan = widgetData.getString("plan_$day", null)
        val minutes = widgetData.getInt("study_$day", 0)
        val endsAt = widgetData.getLong("focus_ends", 0L)

        val study = when {
            endsAt > now.time ->
                "Focusing until " + DateFormat.getTimeFormat(context).format(Date(endsAt))
            minutes >= 60 -> "Studied ${minutes / 60} h ${minutes % 60} min today"
            else -> "Studied $minutes min today"
        }

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.today_widget).apply {
                setTextViewText(R.id.widget_title, title)
                setTextViewText(
                    R.id.widget_plan,
                    if (plan.isNullOrEmpty()) "Nothing planned today" else plan,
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
}
