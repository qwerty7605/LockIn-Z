package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Opens the phone's email app with a message written in it, for
 * email_app.dart. Whether it's sent is up to the user, there.
 */
class EmailApp(private val activity: Activity, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "lockin_z/email").setMethodCallHandler { call, result ->
            when (call.method) {
                "write" -> result.success(write(call))
                else -> result.notImplemented()
            }
        }
    }

    /** False if the phone has no email app. */
    private fun write(call: MethodCall): Boolean {
        val to = call.argument<String>("to")!!
        val subject = call.argument<String>("subject")!!
        val text = call.argument<String>("text")!!
        val pictures = call.argument<List<String>>("pictures")!!.map {
            FileProvider.getUriForFile(activity, "${activity.packageName}.report_pictures", File(it))
        }
        val message = if (pictures.isEmpty()) {
            val words = "subject=${Uri.encode(subject)}&body=${Uri.encode(text)}"
            Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:${Uri.encode(to, "@")}?$words"))
        } else {
            // Such a link can't bring files, and what can goes to any app.
            // The selector leaves the email apps of those. No app would be
            // left with a type said here, as a link to an address has none.
            Intent(if (pictures.size == 1) Intent.ACTION_SEND else Intent.ACTION_SEND_MULTIPLE).apply {
                selector = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
                putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
                if (pictures.size == 1) {
                    putExtra(Intent.EXTRA_STREAM, pictures.single())
                } else {
                    putParcelableArrayListExtra(Intent.EXTRA_STREAM, ArrayList(pictures))
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        }
        // For the link too: some email apps stop reading its words at a "&".
        message.putExtra(Intent.EXTRA_SUBJECT, subject)
        message.putExtra(Intent.EXTRA_TEXT, text)
        return try {
            activity.startActivity(message)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
