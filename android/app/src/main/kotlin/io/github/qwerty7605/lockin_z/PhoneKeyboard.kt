package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.os.Build
import android.view.InputDevice
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.InputMethodManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Has the phone's keyboard start over with a text box, for
 * phone_keyboard.dart.
 *
 * Android tells keyboards when another text box is opened, but takes all of
 * this app's for the same one: the view that Flutter draws everything in.
 */
class PhoneKeyboard(private val activity: Activity, messenger: BinaryMessenger) {
    private val keyboard = activity.getSystemService(InputMethodManager::class.java)

    init {
        MethodChannel(messenger, "lockin_z/keyboard").setMethodCallHandler { call, result ->
            when (call.method) {
                "takesPens" -> result.success(takesPens())
                "startOver" -> {
                    startOver()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Whether the phone knows a pen from a finger, and Android lets people
     * write in Flutter's text boxes with one, which it does since 14.
     */
    private fun takesPens() =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            InputDevice.getDeviceIds().any {
                InputDevice.getDevice(it)?.supportsSource(InputDevice.SOURCE_STYLUS) == true
            }

    /**
     * Brings up the keyboard as for a new text box. What's typed in the one
     * that's open stays as it is.
     */
    private fun startOver() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        val flutter = activity.findViewById<View>(FlutterActivity.FLUTTER_VIEW_ID)
        // Otherwise a web page is typed in, whose text boxes aren't Flutter's.
        if (flutter?.isFocused != true) return
        val parent = flutter.parent as? ViewGroup ?: return
        val other = View(activity).apply {
            isFocusable = true
            isFocusableInTouchMode = true
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        // Android does nothing when asked to show what it thinks shows.
        keyboard.hideSoftInputFromWindow(flutter.windowToken, 0)
        parent.addView(other, 1, 1)
        other.requestFocus()
        // Android only looks where the focus is when it's asked something.
        // Without this, it would miss that it was gone.
        keyboard.isActive(other)
        flutter.requestFocus()
        keyboard.showSoftInput(flutter, 0)
        parent.removeView(other)
    }
}
