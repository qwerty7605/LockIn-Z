package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/**
 * Where the reminder leads that was tapped to open the app, or the note about
 * an alarm. For reminders.dart.
 *
 * flutter_local_notifications says so in the message that opens the app, but
 * any other app can send one just like it. So it's read here, and Flutter
 * only goes to places it knows.
 */
class OpenedReminder(private val activity: Activity) {
    private var channel: MethodChannel? = null

    /** Where the last one leads; null once Flutter has taken it. */
    private var place: String? = null

    /**
     * Reads one at a time, and forgets those that wait behind the newest:
     * another app may send any number, or one that takes forever.
     */
    private val thread =
        ThreadPoolExecutor(
            0, 1, 10, TimeUnit.SECONDS, ArrayBlockingQueue(1),
            ThreadPoolExecutor.DiscardOldestPolicy(),
        )

    fun answer(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "lockin_z/opened_reminder").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> {
                        result.success(place)
                        place = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    /** Finds out where the reminder leads that sent [intent], if one did. */
    fun open(intent: Intent?) {
        if (intent?.action != TAPPED ||
            // Opened from the recent apps, with what it was opened with once.
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        ) {
            return
        }
        thread.execute {
            val leadsTo = try {
                // Finds only Android's own classes, not the app's libraries'.
                intent.setExtrasClassLoader(Uri::class.java.classLoader)
                intent.getStringExtra(PLACE)
            } catch (e: Throwable) {
                // Not a reminder, but something made to close the app.
                null
            }
            if (leadsTo == null || leadsTo.length > LONGEST) return@execute
            activity.runOnUiThread {
                place = leadsTo
                channel?.invokeMethod("opened", null)
            }
        }
    }

    fun close() {
        thread.shutdownNow()
    }

    companion object {
        /** What flutter_local_notifications calls these. */
        private const val TAPPED = "SELECT_NOTIFICATION"
        private const val PLACE = "payload"
        private const val LONGEST = 100

        /** Opens the app at [place], in the words of reminder_place.dart. */
        fun intentTo(context: Context, place: String): Intent =
            Intent(context, MainActivity::class.java)
                .setAction(TAPPED)
                .putExtra(PLACE, place)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
}
