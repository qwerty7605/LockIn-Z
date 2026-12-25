package io.github.qwerty7605.lockin_z

import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import java.lang.ref.WeakReference
import java.util.concurrent.Executors

/**
 * Makes the noise while an alarm rings: its sound, again and again, and
 * buzzing. The app plays it itself, as phones' own alarm clocks do. Phones
 * on silent don't all let a notification's sound through, also when it's an
 * alarm's: HyperOS 3 doesn't.
 *
 * Android lets an app start this from the background when it may set alarms
 * to the minute. See [Alarms.ring] for when it may not.
 */
class AlarmService : Service() {
    private val main = Handler(Looper.getMainLooper())

    /** Opening a sound can take long, when it's another app's to give. */
    private val opener = Executors.newSingleThreadExecutor()
    private val audio by lazy { getSystemService(AudioManager::class.java) }
    private val buzzer by lazy { getSystemService(Vibrator::class.java) }
    private var player: MediaPlayer? = null
    private var isNoisy = false
    private var isOver = false

    /** Nobody was there to stop it. */
    private val end = Runnable { Alarms(this).ended(until = 0) }

    /** Doesn't wait for a sound any longer. */
    private val beep = Runnable { if (player == null) play(open(Alarms(this).beeps)) }

    /** Other apps' sound pauses meanwhile. A call that comes in changes this. */
    private val focus: AudioFocusRequest? by lazy {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return@lazy null
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(Alarms.RINGING_SOUND)
            .setOnAudioFocusChangeListener({ settleVolume() }, main)
            .build()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        running = WeakReference(this)
        main.removeCallbacks(end)
        main.postDelayed(end, Alarms.RINGS_FOR)
        show()
        return START_NOT_STICKY
    }

    /** Shows what rings now, and ends when nothing does. */
    private fun show() {
        if (isOver) return
        val alarms = Alarms(this)
        val ringing = alarms.ringing()
        try {
            // Also when it was stopped already: Android closes an app whose
            // service was started for the foreground and doesn't come there.
            startForeground(Alarms.RINGING_NOTE, alarms.ringingNotification(ringing, hasSound = false))
        } catch (e: RuntimeException) {
            // Not allowed after all.
            isOver = true
            alarms.ringAlone()
            return stopSelf()
        }
        if (ringing.isEmpty()) {
            isOver = true
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        } else if (!isNoisy) {
            isNoisy = true
            makeNoise(alarms)
        }
    }

    private fun makeNoise(alarms: Alarms) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let(audio::requestAudioFocus)
        }
        buzz()
        opener.execute {
            val sound = open(alarms.sound()) ?: open(alarms.beeps)
            main.post { play(sound) }
        }
        main.postDelayed(beep, PATIENCE)
    }

    /** A player ready for [sound]; null if the phone can't play it. */
    private fun open(sound: Uri): MediaPlayer? {
        val player = MediaPlayer()
        return try {
            player.setAudioAttributes(Alarms.RINGING_SOUND)
            player.setDataSource(this, sound)
            player.isLooping = true
            player.prepare()
            player
        } catch (e: Exception) {
            player.release()
            null
        }
    }

    /** Plays [opened], unless something does already, or it's over. */
    private fun play(opened: MediaPlayer?) {
        if (opened == null) return
        if (isOver || player != null) return opened.release()
        player = opened
        opened.setOnErrorListener { failed, _, _ ->
            // Beeps in a moment: the phone may have to start its sound again.
            failed.release()
            player = null
            main.postDelayed(beep, PATIENCE)
            true
        }
        settleVolume()
        opened.start()
    }

    /** Rings softly in someone's ear while they're on the phone. */
    private fun settleVolume() {
        val isCalling =
            when (audio.mode) {
                AudioManager.MODE_IN_CALL,
                AudioManager.MODE_IN_COMMUNICATION,
                AudioManager.MODE_RINGTONE,
                -> true
                else -> false
            }
        val volume = if (isCalling) 0.1f else 1f
        player?.setVolume(volume, volume)
    }

    private fun buzz() {
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ->
                buzzer?.vibrate(
                    VibrationEffect.createWaveform(Alarms.BUZZ, 0),
                    VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
                )
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                @Suppress("DEPRECATION")
                buzzer?.vibrate(VibrationEffect.createWaveform(Alarms.BUZZ, 0), Alarms.RINGING_SOUND)
            else ->
                @Suppress("DEPRECATION")
                buzzer?.vibrate(Alarms.BUZZ, 0, Alarms.RINGING_SOUND)
        }
    }

    override fun onDestroy() {
        isOver = true
        main.removeCallbacksAndMessages(null)
        opener.shutdown()
        player?.release()
        player = null
        buzzer?.cancel()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let(audio::abandonAudioFocusRequest)
        }
        if (running?.get() === this) running = null
        letSleep()
        super.onDestroy()
    }

    internal companion object {
        /** How long the user's sound may take to start, in milliseconds. */
        private const val PATIENCE = 3000L

        private var running: WeakReference<AlarmService>? = null

        /** Keeps the phone from falling asleep again before the noise is over. */
        private var awake: PowerManager.WakeLock? = null

        /** Makes noise for what rings. Returns false if Android doesn't let it. */
        fun start(context: Context): Boolean {
            stayAwake(context)
            val intent = Intent(context, AlarmService::class.java)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                true
            } catch (e: RuntimeException) {
                letSleep()
                false
            }
        }

        /** Has the one that runs, if any, show what rings now, or end. */
        fun refresh() {
            Handler(Looper.getMainLooper()).post { running?.get()?.show() }
        }

        @Synchronized
        private fun stayAwake(context: Context) {
            letSleep()
            awake =
                context.getSystemService(PowerManager::class.java)
                    .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "lockin_z:alarm")
                    .apply { acquire(Alarms.RINGS_FOR + PATIENCE) }
        }

        @Synchronized
        private fun letSleep() {
            awake?.takeIf { it.isHeld }?.release()
            awake = null
        }
    }
}
