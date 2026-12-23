package io.github.qwerty7605.lockin_z

import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.widget.RemoteViews

/**
 * The home screen widgets' colors: light or dark as the app is, which writes
 * its choice for them (see HomeWidgetRepository in Dart). They're light until
 * it did.
 */
internal class WidgetLook(private val context: Context, widgetData: SharedPreferences) {
    private val dark = widgetData.getString("look", null)

    /** Colors a widget's card and its words, some of which are [quiet]. */
    fun card(views: RemoteViews, id: Int, words: List<Int>, quiet: List<Int> = emptyList()) {
        background(
            views,
            id,
            R.drawable.widget_background,
            R.drawable.widget_background_dark,
            R.drawable.widget_background_with_phone,
        )
        for (word in words) text(views, word, "#1C1C1C", "#EDEDED")
        for (word in quiet) text(views, word, "#545454", "#B8B8B8")
    }

    fun button(views: RemoteViews, id: Int) = background(
        views,
        id,
        R.drawable.widget_button,
        R.drawable.widget_button_dark,
        R.drawable.widget_button_with_phone,
    )

    /** The home screen picks between the two of [withPhone] itself. */
    private fun background(views: RemoteViews, id: Int, light: Int, dark: Int, withPhone: Int) =
        views.setInt(
            id,
            "setBackgroundResource",
            when (this.dark) {
                "always" -> dark
                "withPhone" -> withPhone
                else -> light
            },
        )

    private fun text(views: RemoteViews, id: Int, light: String, dark: String) {
        val (day, night) = Color.parseColor(light) to Color.parseColor(dark)
        when (this.dark) {
            "always" -> views.setTextColor(id, night)
            "withPhone" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setColorInt(id, "setTextColor", day, night)
                } else {
                    // Until it's drawn again, at most half an hour later.
                    views.setTextColor(id, if (isPhoneDark()) night else day)
                }
            else -> views.setTextColor(id, day)
        }
    }

    private fun isPhoneDark(): Boolean {
        val mode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return mode == Configuration.UI_MODE_NIGHT_YES
    }
}
