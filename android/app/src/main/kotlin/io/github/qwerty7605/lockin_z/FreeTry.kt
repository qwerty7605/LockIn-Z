package io.github.qwerty7605.lockin_z

import android.annotation.SuppressLint
import android.content.Context
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.util.Locale

/**
 * Stands for this device, for its one free try of the study tools (see
 * free_try_device.dart). Android gives every app another number for that,
 * which stays when the app is installed again. Only its SHA-256 leaves this
 * class, so nobody can get back to the number, or compare it with what other
 * apps have. Nothing else uses it, reports of problems least of all.
 */
class FreeTry(private val context: Context, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "lockin_z/free_try").setMethodCallHandler { call, result ->
            when (call.method) {
                "device" -> result.success(device())
                else -> result.notImplemented()
            }
        }
    }

    @SuppressLint("HardwareIds")
    private fun device(): String? {
        val id = Settings.Secure.getString(context.contentResolver, Settings.Secure.ANDROID_ID)
        if (id.isNullOrEmpty()) return null
        return MessageDigest.getInstance("SHA-256")
            .digest("LockIn Z free try $id".toByteArray())
            .joinToString("") { "%02x".format(Locale.ROOT, it) }
    }
}
