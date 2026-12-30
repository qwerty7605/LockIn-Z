package io.github.qwerty7605.lockin_z

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONException
import org.json.JSONObject
import java.text.ParseException
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.roundToInt

/**
 * The exam countdown widget: days left to the next exam in the planner,
 * big, and to the few after it. The app writes their dates (see
 * HomeWidgetRepository in Dart) and the widget counts the days itself, so
 * it's right each day without the app. Tapping it opens the planner.
 */
class ExamWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val (kind, exams) = read(widgetData.getString("exams", null))
        val first = exams.firstOrNull()
        val rest = exams.drop(1).joinToString("\n") { "${daysText(it.days)} · ${it.title}" }

        val look = WidgetLook(context, widgetData)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.exam_widget).apply {
                look.card(
                    this,
                    R.id.exam_root,
                    words = listOf(
                        R.id.exam_heading,
                        R.id.exam_days,
                        R.id.exam_first,
                        R.id.exam_rest,
                    ),
                )
                setTextViewText(R.id.exam_heading, "$kind countdown")
                if (first == null) {
                    setViewVisibility(R.id.exam_days, View.GONE)
                    setTextViewText(R.id.exam_first, "None coming up")
                } else {
                    setViewVisibility(R.id.exam_days, View.VISIBLE)
                    setTextViewText(R.id.exam_days, daysText(first.days))
                    setTextViewText(R.id.exam_first, "${first.title} · ${first.date}")
                }
                setTextViewText(R.id.exam_rest, rest)
                setViewVisibility(R.id.exam_rest, if (rest.isEmpty()) View.GONE else View.VISIBLE)
                setOnClickPendingIntent(
                    R.id.exam_root,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("lockinz://planner"),
                    ),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private class Exam(val days: Int, val title: String, val date: String)

    /** The exam kind's name and the exams from today on. */
    private fun read(json: String?): Pair<String, List<Exam>> {
        if (json.isNullOrEmpty()) return "Exam" to emptyList()
        return try {
            val data = JSONObject(json)
            val days = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            val shown = SimpleDateFormat("EEE, MMM d", Locale.getDefault())
            val today = days.parse(days.format(Date()))!!
            val list = data.getJSONArray("list")
            val exams = mutableListOf<Exam>()
            for (i in 0 until list.length()) {
                val exam = list.getJSONObject(i)
                val day = days.parse(exam.getString("d")) ?: continue
                // Rounded, as a day may be an hour short or long.
                val left = ((day.time - today.time) / 86_400_000.0).roundToInt()
                if (left >= 0) exams += Exam(left, exam.getString("t"), shown.format(day))
            }
            data.optString("k", "Exam") to exams
        } catch (e: JSONException) {
            "Exam" to emptyList()
        } catch (e: ParseException) {
            "Exam" to emptyList()
        }
    }

    private fun daysText(days: Int) = when (days) {
        0 -> "Today"
        1 -> "Tomorrow"
        else -> "$days days"
    }
}
