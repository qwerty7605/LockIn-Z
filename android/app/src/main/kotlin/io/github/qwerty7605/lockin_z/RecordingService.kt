package io.github.qwerty7605.lockin_z

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Keeps the app allowed to record while it's in the background.
 *
 * Android silences the microphone of apps in the background unless they run
 * a foreground service of the microphone type, which shows a notification.
 * The recording itself happens in Flutter; see background_recording.dart.
 *
 * The app starts this service with startService while it's on screen, and
 * the service then moves itself to the foreground. Unlike
 * startForegroundService, that can't crash the app when recording fails to
 * start and the service is stopped at once. Started again while running,
 * it updates the notification to say whether recording is paused.
 */
class RecordingService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val paused = intent?.getBooleanExtra(EXTRA_PAUSED, false) ?: false
            val notification = buildNotification(paused)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: RuntimeException) {
            // Recording still works while the app is on screen.
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun buildNotification(paused: Boolean): Notification {
        val builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                getSystemService(NotificationManager::class.java)
                    .createNotificationChannel(
                        NotificationChannel(
                            CHANNEL_ID,
                            "Recording",
                            NotificationManager.IMPORTANCE_LOW,
                        ),
                    )
                Notification.Builder(this, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
        builder
            .setSmallIcon(R.drawable.ic_recording)
            .setContentTitle(if (paused) "Recording paused" else "Recording audio")
            .setContentText("Tap to go back to your notes.")
            .setOngoing(true)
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

    companion object {
        /** Whether recording is paused, for the notification to say so. */
        const val EXTRA_PAUSED = "paused"

        private const val CHANNEL_ID = "recording"
        private const val NOTIFICATION_ID = 1
    }
}
