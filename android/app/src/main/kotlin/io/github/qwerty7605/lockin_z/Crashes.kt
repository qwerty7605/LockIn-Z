package io.github.qwerty7605.lockin_z

import android.content.Context
import java.io.File
import org.json.JSONArray
import org.json.JSONObject

/**
 * Keeps what the last crashes of the app's Android part were, for a report
 * the user may send: the kind of error and where in the code. Never what the
 * error says, which may name a file or have words of the user's in it.
 */
object Crashes {
    private const val MOST = 3
    private const val MOST_PLACES = 6

    /** From now on, notes each crash before the app closes. */
    fun note(context: Context) {
        val before = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            try {
                add(context, error)
            } catch (e: Throwable) {
                // Out of memory, or of room. The app closes either way.
            }
            before?.uncaughtException(thread, error)
        }
    }

    /** The last crashes, the last one first, as noted_error.dart reads them. */
    fun all(context: Context): List<Map<String, Any>> =
        try {
            val crashes = JSONArray(file(context).readText())
            (0 until crashes.length()).map { i ->
                val crash = crashes.getJSONObject(i)
                val places = crash.getJSONArray("places")
                mapOf(
                    "kind" to crash.getString("kind"),
                    "part" to "Android",
                    "places" to (0 until places.length()).map(places::getString),
                    "at" to crash.getLong("at"),
                )
            }
        } catch (e: Exception) {
            // None yet, or the phone went off while it was written.
            emptyList()
        }

    private fun add(context: Context, error: Throwable) {
        // What started it all comes last, and says the most.
        val cause = generateSequence(error) { it.cause }.take(10).last()
        val crash = JSONObject()
            .put("kind", cause.javaClass.name)
            .put("at", System.currentTimeMillis())
            .put(
                "places",
                JSONArray(
                    cause.stackTrace.take(MOST_PLACES).map {
                        "${it.className}.${it.methodName}:${it.lineNumber}"
                    },
                ),
            )
        val crashes = JSONArray().put(crash)
        for (earlier in all(context).take(MOST - 1)) crashes.put(JSONObject(earlier))
        file(context).writeText(crashes.toString())
    }

    private fun file(context: Context) = File(context.filesDir, "crashes.json")
}
