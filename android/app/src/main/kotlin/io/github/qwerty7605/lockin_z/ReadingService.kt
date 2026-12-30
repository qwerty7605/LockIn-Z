package io.github.qwerty7605.lockin_z

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Lets the app go on reading aloud with the screen off or another app open,
 * with a notification to pause or stop it. Android would halt the app
 * otherwise. The app starts it while it's on the screen; see
 * RecordingService for why with startService.
 *
 * It also has reading pause for a call or another app's sound, and when
 * headphones are pulled out, so notes aren't read to the whole bus.
 */
class ReadingService : Service() {
    private var isReading = false
    private var focus: AudioFocusRequest? = null
    private var awake: PowerManager.WakeLock? = null

    private val unplugged = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = pause()
    }

    private val onFocus = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) pause()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        // Only Android itself sends it.
        registerReceiver(unplugged, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_TOGGLE -> ReadingAloud.open?.tell("toggle") ?: stopSelf()
            ACTION_STOP -> {
                ReadingAloud.open?.tell("stop")
                stopSelf()
            }
            else -> {
                isReading = intent?.getBooleanExtra(EXTRA_READING, false) ?: false
                show()
                if (isReading) hold() else letGo()
            }
        }
        return START_NOT_STICKY
    }

    private fun pause() {
        if (isReading) ReadingAloud.open?.tell("pause")
    }

    private fun show() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    buildNotification(),
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
                )
            } else {
                startForeground(NOTIFICATION_ID, buildNotification())
            }
        } catch (e: RuntimeException) {
            // Reading still works while the app is on the screen.
            stopSelf()
        }
    }

    /** Takes the sound, and keeps the phone from dozing between sentences. */
    private fun hold() {
        val audio = getSystemService(AudioManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = focus ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .setOnAudioFocusChangeListener(onFocus)
                // Words can't be followed under other sound.
                .setWillPauseWhenDucked(true)
                .build()
                .also { focus = it }
            audio.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(onFocus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
        }
        val lock = awake ?: getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "lockin_z:reading")
            .apply { setReferenceCounted(false) }
            .also { awake = it }
        lock.acquire(LONGEST)
    }

    private fun letGo() {
        val audio = getSystemService(AudioManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let(audio::abandonAudioFocusRequest)
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(onFocus)
        }
        awake?.let { if (it.isHeld) it.release() }
    }

    override fun onDestroy() {
        isReading = false
        unregisterReceiver(unplugged)
        letGo()
        super.onDestroy()
    }

    /** Says nothing of what's read: it can show on the lock screen. */
    private fun buildNotification(): Notification {
        val builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                getSystemService(NotificationManager::class.java).createNotificationChannel(
                    NotificationChannel(CHANNEL_ID, "Reading aloud", NotificationManager.IMPORTANCE_LOW),
                )
                Notification.Builder(this, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
        builder
            .setSmallIcon(R.drawable.ic_reading)
            .setContentTitle(if (isReading) "Reading aloud" else "Reading paused")
            .setContentText("Tap to go back to the app.")
            .setOngoing(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(button(if (isReading) "Pause" else "Go on", ACTION_TOGGLE))
            .addAction(button("Stop", ACTION_STOP))
        packageManager.getLaunchIntentForPackage(packageName)?.let { launch ->
            builder.setContentIntent(
                PendingIntent.getActivity(this, 0, launch, PendingIntent.FLAG_IMMUTABLE),
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder.build()
    }

    private fun button(name: String, action: String) = Notification.Action.Builder(
        Icon.createWithResource(this, R.drawable.ic_reading),
        name,
        PendingIntent.getService(
            this,
            0,
            Intent(this, ReadingService::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE,
        ),
    ).build()

    companion object {
        /** Whether it reads now, or is paused. */
        const val EXTRA_READING = "reading"

        private const val ACTION_TOGGLE = "io.github.qwerty7605.lockin_z.TOGGLE_READING"
        private const val ACTION_STOP = "io.github.qwerty7605.lockin_z.STOP_READING"
        private const val CHANNEL_ID = "reading"

        /** Beside RecordingService's. */
        private const val NOTIFICATION_ID = 3

        /** The app asks again with each sentence. */
        private const val LONGEST = 5 * 60 * 1000L
    }
}
