package io.github.qwerty7605.lockin_z

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Android wakes this, and the app with it, when an alarm is due, when its
 * buttons are tapped, and when alarms have to be set again. No other app can.
 */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val alarms = Alarms(context)
        when (intent.action) {
            RING -> alarms.ring(Alarm.of(intent))
            STOP -> alarms.stop()
            SNOOZE -> alarms.snooze()
            UNSNOOZE -> alarms.unsnooze()
            ENDED -> alarms.ended(intent.getIntExtra("id", 0), intent.getLongExtra("until", 0))
            Intent.ACTION_LOCKED_BOOT_COMPLETED,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
            -> alarms.setAgain()
        }
    }

    internal companion object {
        const val RING = "ring"
        const val STOP = "stop"
        const val SNOOZE = "snooze"
        const val UNSNOOZE = "unsnooze"
        const val ENDED = "ended"
    }
}
