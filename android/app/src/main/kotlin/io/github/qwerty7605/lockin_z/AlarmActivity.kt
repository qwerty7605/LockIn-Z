package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.TextView
import java.lang.ref.WeakReference

/**
 * Fills the screen while an alarm rings, over the lock screen too: what it's
 * for, and buttons to stop or snooze it. It shows nothing else of the app,
 * and closes with the alarm.
 */
class AlarmActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1) {
            // Later versions read these from the manifest.
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        // The volume buttons change how loud it rings.
        volumeControlStream = AudioManager.STREAM_ALARM
        setContentView(R.layout.alarm)
        findViewById<Button>(R.id.alarm_stop).setOnClickListener { Alarms(this).stop() }
        findViewById<Button>(R.id.alarm_snooze).apply {
            text = "Snooze ${Alarms.SNOOZE_MINUTES} min"
            setOnClickListener { Alarms(this@AlarmActivity).snooze() }
        }
    }

    override fun onStart() {
        super.onStart()
        shown = WeakReference(this)
        show()
    }

    override fun onStop() {
        if (shown?.get() === this) shown = null
        super.onStop()
    }

    private fun show() {
        val alarms = Alarms(this)
        val ringing = alarms.ringing()
        val last = ringing.firstOrNull() ?: return finishAndRemoveTask()
        findViewById<TextView>(R.id.alarm_title).text = alarms.titleOf(last)
        findViewById<TextView>(R.id.alarm_when).text = alarms.whenText(last)
        findViewById<TextView>(R.id.alarm_others).apply {
            // At the same time, such as a class and what's due in it.
            text = ringing.drop(1).map(alarms::titleOf).distinct().joinToString("\n")
            visibility = if (ringing.size > 1) View.VISIBLE else View.GONE
        }
    }

    internal companion object {
        private var shown: WeakReference<AlarmActivity>? = null

        /** Has the one on screen, if any, show what's ringing now. */
        fun refresh() {
            Handler(Looper.getMainLooper()).post {
                shown?.get()?.takeIf { !it.isFinishing }?.show()
            }
        }
    }
}
