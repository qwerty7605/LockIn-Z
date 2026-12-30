package io.github.qwerty7605.lockin_z

import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.text.format.DateFormat
import android.text.format.DateUtils
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * One time the phone rings: at [at], for what [title] says, which starts at
 * [starts], or for a test if that's null. What lasts [allDay] starts with
 * the day. Times are in milliseconds since 1970. [id] tells it from the
 * others there are.
 */
internal data class Alarm(
    val id: Int,
    val at: Long,
    val title: String,
    val starts: Long?,
    val allDay: Boolean = false,
) {
    fun toJson(): JSONObject =
        JSONObject().put("id", id).put("at", at).put("title", title).putOpt("starts", starts)
            .put("allDay", allDay)

    /** Puts it in [intent], for [of] to take out again. */
    fun into(intent: Intent): Intent =
        intent.putExtra("id", id).putExtra("at", at).putExtra("title", title)
            .putExtra("allDay", allDay)
            .apply { if (starts != null) putExtra("starts", starts) }

    companion object {
        fun of(json: JSONObject) =
            Alarm(
                json.getInt("id"),
                json.getLong("at"),
                json.getString("title"),
                if (json.has("starts")) json.getLong("starts") else null,
                json.optBoolean("allDay"),
            )

        fun of(intent: Intent) =
            Alarm(
                intent.getIntExtra("id", 0),
                intent.getLongExtra("at", 0),
                intent.getStringExtra("title").orEmpty(),
                if (intent.hasExtra("starts")) intent.getLongExtra("starts", 0) else null,
                intent.getBooleanExtra("allDay", false),
            )
    }
}

/**
 * Rings for classes and what else is in the planner, with the app closed too.
 *
 * Android's own alarm clock wakes [AlarmReceiver] when it's time. Then
 * [AlarmService] makes the noise, with a notification to stop it by. On a
 * locked phone [AlarmActivity] fills the screen.
 *
 * The alarms are kept where they can be read before the phone is unlocked
 * for the first time after a restart, so they ring then too.
 */
internal class Alarms(context: Context) {
    private val context: Context = context.applicationContext ?: context
    private val clock = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val kept: SharedPreferences =
        context.createDeviceProtectedStorageContext()
            .getSharedPreferences("alarms", Context.MODE_PRIVATE)

    /** The alarms there are, as they were when a change to them began. */
    private class Lists(
        /** The planner's, still to ring. */
        var planned: List<Alarm>,
        /** Snoozed ones and tests, still to ring. */
        var later: List<Alarm>,
        /** Those that ring, at the time they began to. */
        var ringing: List<Alarm>,
    ) {
        /** IDs no alarm has. */
        fun freeIds(): Iterator<Int> {
            val taken = (planned + later + ringing).map { it.id }.toSet()
            return generateSequence(1) { it + 1 }.filter { it !in taken }.iterator()
        }
    }

    /**
     * Rings for each of [alarms] from now on, whatever ID they have, and for
     * none planned before.
     */
    fun plan(alarms: List<Alarm>) = change {
        tidy()
        // One whose time has come rings any moment now.
        val (due, old) = planned.partition { it.at <= System.currentTimeMillis() }
        planned = due
        val ids = freeIds()
        val new = alarms.map { it.copy(id = ids.next()) }
        val taken = new.map { it.id }.toSet()
        old.filter { it.id !in taken }.forEach(::disarm)
        // Those set already too: some phones forget them when they stop the app.
        new.forEach(::arm)
        planned = due + new
    }

    /** Rings once, [delay] from now, for the user to try it. */
    fun test(delay: Long) = change {
        ringLater(listOf(Alarm(0, 0, "Test alarm", starts = null)), System.currentTimeMillis() + delay)
    }

    /** Rings for [alarm], whose time has come. */
    fun ring(alarm: Alarm) {
        // With nothing on the screen to stop it by, it'd only be noise.
        val rings = canRing()
        change {
            planned = planned - alarm
            later = later - alarm
            if (later.isEmpty()) notifications.cancel(TAG, SNOOZED_NOTE)
            if (rings) ringing = ringing + alarm.copy(at = System.currentTimeMillis())
        }
        if (!rings) return
        if (!isOnTime() || !AlarmService.start(context)) ringAlone()
        AlarmActivity.refresh()
    }

    /**
     * Has the notification itself ring for what [AlarmService] may not: as
     * loud as the phone lets one be, which is better than nothing.
     */
    fun ringAlone() {
        val ringing = ringing()
        if (ringing.isEmpty()) return
        notifications.notify(RINGING_NOTE, ringingNotification(ringing, hasSound = true))
    }

    /** What rings now, the last to start first. */
    fun ringing(): List<Alarm> = synchronized(LOCK) { lists().ringing.reversed() }

    /** Stops what rings. */
    fun stop() = finish { hush() }

    /** Stops what rings, to ring again in a few minutes. */
    fun snooze() = finish {
        val snoozed = hush()
        if (snoozed.isEmpty()) return@finish
        val at = System.currentTimeMillis() + SNOOZE_MINUTES * MINUTE
        ringLater(snoozed, at)
        notifications.notify(
            TAG,
            SNOOZED_NOTE,
            note("Snoozed until ${time(at)}", snoozed.joinToString(", ") { it.title }, snoozed.last())
                .setOngoing(true)
                .addAction(action("Stop", AlarmReceiver.UNSNOOZE))
                .build(),
        )
    }

    /** Has what was snoozed not ring again. */
    fun unsnooze() = change {
        later.forEach(::disarm)
        later = emptyList()
        notifications.cancel(TAG, SNOOZED_NOTE)
    }

    /**
     * Stops what rings, as the user swiped it away, or nobody was there to
     * stop it [until] it had to end.
     */
    fun ended(until: Long) = finish {
        val rang = hush()
        if (System.currentTimeMillis() >= until - SECOND) rang.forEach(::missed)
    }

    /** Has nothing ring any more, as [work] does, and shows that. */
    private fun finish(work: Lists.() -> Unit) {
        change(work)
        AlarmService.refresh()
        AlarmActivity.refresh()
    }

    /**
     * Sets the alarms again: Android forgets them when the phone restarts,
     * and those set before the user allowed exact times ring late.
     */
    fun setAgain() = change {
        tidy()
        (planned + later).forEach(::arm)
    }

    /** What `AlarmState` in alarms.dart says. */
    fun state(): Map<String, Any?> {
        change { tidy() }
        return mapOf(
            "canRing" to canRing(),
            "onTime" to isOnTime(),
            "fullScreen" to mayFillScreen(),
            "volume" to volume(),
            "sound" to soundTitle(),
            "maker" to Build.MANUFACTURER,
            "silencedTitle" to kept.getString(SILENCED_TITLE, null),
            "silencedAt" to kept.getLong(SILENCED_AT, 0),
        )
    }

    fun forgetSilenced() {
        kept.edit().remove(SILENCED_TITLE).remove(SILENCED_AT).commit()
    }

    /** How loud the phone's alarms are, from 0 to 1. */
    private fun volume(): Double {
        val audio = context.getSystemService(AudioManager::class.java)
        val most = audio.getStreamMaxVolume(AudioManager.STREAM_ALARM)
        return audio.getStreamVolume(AudioManager.STREAM_ALARM) / most.coerceAtLeast(1).toDouble()
    }

    /** Makes the phone's alarms easy to hear, and shows how loud they are. */
    fun turnUp() {
        val audio = context.getSystemService(AudioManager::class.java)
        val loud = audio.getStreamMaxVolume(AudioManager.STREAM_ALARM) * 3 / 4
        try {
            audio.setStreamVolume(
                AudioManager.STREAM_ALARM,
                maxOf(loud, audio.getStreamVolume(AudioManager.STREAM_ALARM)),
                AudioManager.FLAG_SHOW_UI,
            )
        } catch (e: SecurityException) {
            // Do Not Disturb keeps it as it is.
        }
    }

    /** The sound the user picked for alarms, or else the phone's own for them. */
    fun chosenSound(): Uri =
        kept.getString(SOUND, null)?.let(Uri::parse) ?: Settings.System.DEFAULT_ALARM_ALERT_URI

    /**
     * What alarms sound like now: [chosenSound] if it can be played, or what
     * comes closest. One Android can't play is silent, and nobody wakes up.
     */
    fun sound(): Uri {
        val chosen = chosenSound()
        // Not there before the phone is first unlocked, or once it's deleted.
        if (chosen != Settings.System.DEFAULT_ALARM_ALERT_URI && canPlay(chosen)) return chosen
        val own = RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_ALARM)
        return when {
            // The user set the phone's to none.
            own == null -> beeps
            // Android plays its own copy, which is empty on some phones.
            canPlay(COPY_OF_DEFAULT) -> Settings.System.DEFAULT_ALARM_ALERT_URI
            canPlay(own) -> own
            else -> beeps
        }
    }

    /**
     * Has alarms make the sound [picked], or the phone's own. Returns whether
     * the app can: it may not open sounds the user added to the phone.
     */
    fun setSound(picked: Uri): Boolean {
        val isOwn = picked == Settings.System.DEFAULT_ALARM_ALERT_URI
        if (!isOwn && !canPlay(picked)) return false
        synchronized(LOCK) {
            val before = channelId()
            kept.edit().putString(SOUND, if (isOwn) null else picked.toString()).commit()
            // Android fixes a channel's sound when it's made, so each has its own.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && channelId() != before) {
                notifications.deleteNotificationChannel(before)
            }
        }
        return true
    }

    /**
     * What [AlarmActivity] says an alarm is for. The phone may hide what
     * notifications say while it's locked, and so does this.
     */
    fun titleOf(alarm: Alarm): String {
        val isLocked = context.getSystemService(KeyguardManager::class.java).isDeviceLocked
        val hides =
            try {
                Settings.Secure.getInt(context.contentResolver, "lock_screen_allow_private_notifications", 1) == 0
            } catch (e: SecurityException) {
                false
            }
        return if (isLocked && hides) "Alarm" else alarm.title
    }

    /** When what [alarm] is for starts, said from now. */
    fun whenText(alarm: Alarm): String {
        val starts = alarm.starts ?: return "This is how your alarms ring."
        if (alarm.allDay) {
            return when (val days = daysUntil(starts)) {
                0 -> "Today"
                1 -> "Tomorrow"
                else -> if (days > 0) "In $days days" else "Since ${date(starts)}"
            }
        }
        val minutes = ((starts - System.currentTimeMillis()) / MINUTE.toDouble()).roundToInt()
        val hours = minutes / 60
        return when {
            minutes < 0 -> "Started at ${time(starts)}"
            minutes == 0 -> "Starting now"
            minutes < 60 -> "In $minutes ${if (minutes == 1) "minute" else "minutes"}, at ${time(starts)}"
            DateUtils.isToday(starts - DateUtils.DAY_IN_MILLIS) -> "Tomorrow at ${time(starts)}"
            minutes % 60 == 0 -> "In $hours ${if (hours == 1) "hour" else "hours"}, at ${time(starts)}"
            else -> "At ${time(starts)}"
        }
    }

    /** The days from today to the one that begins at [day]. */
    private fun daysUntil(day: Long): Int {
        val today =
            Calendar.getInstance().apply {
                for (part in listOf(Calendar.HOUR_OF_DAY, Calendar.MINUTE, Calendar.SECOND, Calendar.MILLISECOND)) {
                    set(part, 0)
                }
            }
        return ((day - today.timeInMillis) / DateUtils.DAY_IN_MILLIS.toDouble()).roundToInt()
    }

    private fun time(at: Long): String = DateFormat.getTimeFormat(context).format(Date(at))

    private fun date(at: Long): String = DateFormat.getMediumDateFormat(context).format(Date(at))

    /** The app's own, which every phone can play. */
    val beeps: Uri = Uri.parse("android.resource://${context.packageName}/${R.raw.timer_beeps}")

    /** What the phone calls the sound alarms make now. */
    private fun soundTitle(): String? {
        fun titleOf(sound: Uri) = RingtoneManager.getRingtone(context, sound)?.getTitle(context)
        return when (val sound = sound()) {
            beeps -> "Beeps"
            chosenSound() -> titleOf(sound)
            // Its own is "Default", with what that is now, if it can tell.
            else -> titleOf(Settings.System.DEFAULT_ALARM_ALERT_URI) ?: titleOf(sound)
        }
    }

    private fun canPlay(sound: Uri): Boolean =
        try {
            context.contentResolver.openAssetFileDescriptor(sound, "r").use { it != null && it.length != 0L }
        } catch (e: Exception) {
            false
        }

    /** Whether the phone shows the app's notifications, to stop alarms by. */
    private fun canRing(): Boolean {
        if (!notifications.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val channel = notifications.getNotificationChannel(RINGING_CHANNEL) ?: return true
        return channel.importance > NotificationManager.IMPORTANCE_NONE
    }

    /** Whether the phone rings on the minute. */
    private fun isOnTime(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || clock.canScheduleExactAlarms()

    private fun mayFillScreen(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
            notifications.canUseFullScreenIntent()

    /** Takes away what rings, and returns it. */
    private fun Lists.hush(): List<Alarm> {
        // The service's own goes with the service.
        notifications.cancel(RINGING_NOTE)
        return ringing.also { ringing = emptyList() }
    }

    /** Rings for [alarms] at [at], beside what's planned. */
    private fun Lists.ringLater(alarms: List<Alarm>, at: Long) {
        val ids = freeIds()
        val again = alarms.map { it.copy(id = ids.next(), at = at) }
        again.forEach(::arm)
        later = later + again
    }

    /**
     * Takes alarms off the lists whose time is over. One is taken off when it
     * rings, so either the phone was off, or it kept them from ringing.
     */
    private fun Lists.tidy() {
        val now = System.currentTimeMillis()
        val lastStart = now - SystemClock.elapsedRealtime()
        val latest = now - if (isOnTime()) MINUTE else HOUR
        val over = (planned + later).filter { it.at < maxOf(latest, lastStart) }.toSet()
        if (over.isEmpty()) return
        planned = planned - over
        later = later - over
        val (whileOff, silenced) = over.partition { it.at < lastStart }
        whileOff.filter { it.starts != null && it.at > now - HOUR }.forEach(::missed)
        silenced.maxByOrNull { it.at }?.let {
            kept.edit().putString(SILENCED_TITLE, it.title).putLong(SILENCED_AT, it.at).commit()
        }
    }

    private fun arm(alarm: Alarm) {
        val ring = broadcast(alarm.id, alarm.into(intent(AlarmReceiver.RING)))
        if (isOnTime()) {
            try {
                clock.setAlarmClock(AlarmManager.AlarmClockInfo(alarm.at, open(alarm)), ring)
                return
            } catch (e: SecurityException) {
                // Not allowed any more, since just now.
            }
        }
        clock.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, alarm.at, ring)
    }

    private fun disarm(alarm: Alarm) {
        clock.cancel(broadcast(alarm.id, intent(AlarmReceiver.RING)))
    }

    /**
     * What to stop [ringing] by, the last to start first. It [hasSound] of
     * its own where [AlarmService] can't make one.
     */
    fun ringingNotification(ringing: List<Alarm>, hasSound: Boolean): Notification {
        val last = ringing.firstOrNull()
        val until = System.currentTimeMillis() + RINGS_FOR
        val ended =
            if (hasSound) intent(AlarmReceiver.ENDED).putExtra("until", until) else intent(AlarmReceiver.STOP)
        val open =
            PendingIntent.getActivity(
                context,
                0,
                Intent(context, AlarmActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE,
            )
        val channel = if (hasSound) soundChannel() else ringingChannel()
        val others = ringing.drop(1).map { it.title }.distinct()
        val builder =
            builder(channel)
                .setContentTitle(last?.title ?: "Alarm")
                .setContentText(
                    (listOfNotNull(last?.let(::whenText)) + others).joinToString(" · "),
                )
                .setCategory(Notification.CATEGORY_ALARM)
                .setContentIntent(open)
                .setFullScreenIntent(open, true)
                .setDeleteIntent(broadcast(0, ended))
                .addAction(action("Stop", AlarmReceiver.STOP))
                .addAction(action("Snooze $SNOOZE_MINUTES min", AlarmReceiver.SNOOZE))
                // For phones that hide what notifications say while locked.
                .setPublicVersion(builder(channel).setContentTitle("Alarm").build())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Android may wait 10 seconds otherwise.
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            builder.setPriority(Notification.PRIORITY_MAX)
        }
        if (!hasSound) return builder.build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            builder.setTimeoutAfter(RINGS_FOR)
        } else {
            clock.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, until, broadcast(0, ended))
            @Suppress("DEPRECATION")
            builder.setSound(sound(), RINGING_SOUND).setVibrate(BUZZ)
        }
        // Repeats the sound and the buzzing until it's gone.
        return builder.build().apply { flags = flags or Notification.FLAG_INSISTENT }
    }

    /** Says that [alarm] rang with nobody there, or that the phone was off. */
    private fun missed(alarm: Alarm) {
        val text = alarm.starts?.takeIf { !alarm.allDay }?.let { "${alarm.title}, ${time(it)}" } ?: alarm.title
        notifications.notify(TAG, -alarm.id, note("Missed alarm", text, alarm).setAutoCancel(true).build())
    }

    /** A notification about [alarm] that makes no sound. */
    private fun note(title: String, text: String, alarm: Alarm): Notification.Builder {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(
                    NOTES_CHANNEL,
                    "Snoozed and missed alarms",
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
        }
        return builder(NOTES_CHANNEL)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(open(alarm))
            .setPublicVersion(builder(NOTES_CHANNEL).setContentTitle(title).build())
    }

    /** The channel of what rings while [AlarmService] makes the noise. */
    private fun ringingChannel(): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(RINGING_CHANNEL, "Alarms", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Ring until they're stopped"
                    setSound(null, null)
                    enableVibration(false)
                },
            )
            // What rang before the service did would be there twice.
            notifications.deleteNotificationChannel(channelId())
        }
        return RINGING_CHANNEL
    }

    /** The channel of what rings by itself, with the sound alarms make now. */
    private fun soundChannel(): String {
        val id = channelId()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(id, "Late alarms", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Ring when LockIn Z may not set alarms on the minute"
                    setSound(sound(), RINGING_SOUND)
                    enableVibration(true)
                    vibrationPattern = BUZZ
                },
            )
        }
        return id
    }

    private fun channelId(): String = "alarms_${Integer.toHexString(sound().hashCode())}"

    private fun builder(channel: String): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }.setSmallIcon(R.drawable.ic_alarm)

    private fun action(label: String, does: String): Notification.Action =
        Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_alarm),
            label,
            broadcast(0, intent(does)),
        ).build()

    private fun intent(does: String) = Intent(context, AlarmReceiver::class.java).setAction(does)

    private fun broadcast(id: Int, intent: Intent): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /** Opens the app at the planner, on the day of what [alarm] is for. */
    private fun open(alarm: Alarm): PendingIntent {
        val starts = alarm.starts ?: return openApp()
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(starts))
        return PendingIntent.getActivity(
            context,
            // The days need one each: Android takes those that differ only in
            // what's put in them for the same.
            TimeUnit.MILLISECONDS.toDays(starts + TimeZone.getDefault().getOffset(starts)).toInt(),
            OpenedReminder.intentTo(context, "planner $day"),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun openApp(): PendingIntent =
        PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )

    /** Does [work] on the alarms there are, and keeps them as it leaves them. */
    private fun change(work: Lists.() -> Unit) = synchronized(LOCK) {
        val lists = lists()
        lists.work()
        kept.edit()
            .putString(PLANNED, write(lists.planned))
            .putString(LATER, write(lists.later))
            .putString(RINGING, write(lists.ringing))
            .commit()
        Unit
    }

    private fun lists() =
        Lists(
            planned = read(PLANNED),
            later = read(LATER),
            // Those the phone took away with the app aren't ringing any more.
            ringing = read(RINGING).filter { it.at > System.currentTimeMillis() - RINGS_FOR - MINUTE },
        )

    private fun read(list: String): List<Alarm> =
        try {
            val json = JSONArray(kept.getString(list, null) ?: "[]")
            List(json.length()) { Alarm.of(json.getJSONObject(it)) }
        } catch (e: JSONException) {
            emptyList()
        }

    private fun write(alarms: List<Alarm>): String = JSONArray(alarms.map(Alarm::toJson)).toString()

    companion object {
        /** The minutes until a snoozed alarm rings again. */
        const val SNOOZE_MINUTES = 5

        private const val SECOND = 1000L
        private const val MINUTE = 60 * SECOND
        private const val HOUR = 60 * MINUTE

        /** How long an alarm rings with nobody there to stop it. */
        const val RINGS_FOR = 3 * MINUTE

        /**
         * The ID of what rings: a service's notification has no tag. The
         * reminders' IDs start far above, and recording has 1.
         */
        const val RINGING_NOTE = 2
        private const val RINGING_CHANNEL = "alarm_ringing"

        /**
         * Keeps the notes apart from the app's other notifications. That an
         * alarm was missed has its ID below 0.
         */
        private const val TAG = "alarm"
        private const val SNOOZED_NOTE = 0
        private const val NOTES_CHANNEL = "alarm_notes"

        private const val PLANNED = "planned"
        private const val LATER = "later"
        private const val RINGING = "ringing"
        private const val SOUND = "sound"
        private const val SILENCED_TITLE = "silencedTitle"
        private const val SILENCED_AT = "silencedAt"

        /** What Android plays for the default alarm sound, also while locked. */
        private val COPY_OF_DEFAULT = Uri.parse("content://settings/system/alarm_alert_cache")

        val BUZZ = longArrayOf(0, 600, 400, 600, 1200)
        val RINGING_SOUND: AudioAttributes =
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()

        /** One at a time changes the alarms: the app does off its main thread. */
        private val LOCK = Any()
    }
}
