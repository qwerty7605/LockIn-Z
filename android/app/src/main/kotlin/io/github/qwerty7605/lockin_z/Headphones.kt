package io.github.qwerty7605.lockin_z

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel

/**
 * Says when headphones come off, run out or lose their connection, just before
 * what plays would go on from the loudspeaker. For headphones.dart, and only
 * while that listens.
 */
class Headphones(private val context: Context, messenger: BinaryMessenger) :
    EventChannel.StreamHandler {

    private val channel = EventChannel(messenger, "lockin_z/headphones")
    private var cameOff: BroadcastReceiver? = null

    init {
        channel.setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = events.success(null)
        }
        // Only Android itself sends it.
        context.registerReceiver(receiver, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
        cameOff = receiver
    }

    override fun onCancel(arguments: Any?) {
        cameOff?.let(context::unregisterReceiver)
        cameOff = null
    }

    /** Stops listening, as the screen it's for closes. */
    fun close() {
        channel.setStreamHandler(null)
        onCancel(null)
    }
}
