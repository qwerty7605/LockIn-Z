package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.app.KeyguardManager
import android.app.admin.DevicePolicyManager
import android.content.Intent
import android.hardware.biometrics.BiometricManager.Authenticators
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.os.SystemClock
import android.provider.Settings
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The app's own lock, for phone_lock.dart. It opens with the phone's own
 * fingerprint, face, PIN, pattern or password. Android asks for that; the
 * app only hears whether it was right.
 *
 * It locks when the user comes back after having been away long enough. What
 * was on the screen then stays covered until Flutter shows the lock instead.
 */
class AppLock(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "lockin_z/app_lock")
    private val phone = activity.getSystemService(KeyguardManager::class.java)

    /**
     * How long the user may be away before it locks, in milliseconds; null
     * while they don't have the app locked at all.
     */
    private var after: Long? = null

    /** Whether the phone's list of recent apps shows nothing of what's open. */
    private var hides = false

    /** Whether it's locked now. */
    var isLocked = false
        private set(value) {
            if (field == value) return
            field = value
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) takeBack(value)
        }

    /**
     * When the user left, on a clock that nobody can set, and that goes on
     * while the phone sleeps.
     */
    private var leftAt: Long? = null

    /**
     * Whether they left for a screen the app opened to get something from,
     * such as the camera.
     */
    private var isFetching = false

    /** Whether they opened the app anew, such as with its icon. */
    private var isOpenedAnew = false

    /** Whether they came back from such a screen, or gave up on it: [resumed] knows. */
    private var mayHaveFetched = false

    /**
     * Whether the alarm that rings goes on top of the app now. Nothing else
     * may, as its Stop button has to be in reach.
     */
    var showsAlarm = false

    private var cover: View? = null

    /** What waits for the user to show it's them. */
    private var asked: Question? = null

    private class Question(val result: MethodChannel.Result) {
        val cancel = CancellationSignal()
    }

    /** Leaves the app when the user goes back. */
    private val leaves =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            OnBackInvokedCallback { activity.moveTaskToBack(true) }
        } else {
            null
        }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "set" -> {
                    after = call.argument<Number>("after")?.toLong()
                    hides = call.argument<Boolean>("hides") == true
                    isLocked = after != null && call.argument<Boolean>("isLocked") == true
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        activity.setRecentsScreenshotEnabled(after == null || !hides)
                    }
                    result.success(null)
                }
                "ask" -> ask(call.arguments as String, result)
                "hasPhoneLock" -> result.success(phone.isDeviceSecure)
                "shown" -> {
                    uncover()
                    result.success(null)
                }
                "leave" -> {
                    activity.moveTaskToBack(true)
                    result.success(null)
                }
                "openSettings" -> {
                    openSettings()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Before the activity opens another screen, with [requestCode] for what it gives back. */
    fun opens(requestCode: Int) {
        isFetching = requestCode >= 0
    }

    /** When the user opens the app with its icon, a reminder or a widget, though it was still open. */
    fun openedAnew() {
        isOpenedAnew = true
    }

    /** When something is in front of the app, though it may still be seen. */
    fun paused() {
        // Before Android 13, this is what keeps an app's picture out of the
        // list of recent apps. It also stops screenshots, so only for now.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU && after != null && hides) {
            activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    /**
     * When the app is in front again. By now it also got what the user
     * picked, or typed on the phone's own page for its PIN.
     */
    fun resumed() {
        if (isOpenedAnew) {
            // Whoever left the camera or that page for another app, and opens
            // this one again, was away.
            isFetching = false
            if (mayHaveFetched) lock() else cameBack()
        } else if (mayHaveFetched) {
            uncover()
        }
        leftAt = null
        mayHaveFetched = false
        isOpenedAnew = false
        isFetching = false
        showsAlarm = false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    /**
     * When the user goes to the home screen, or opens something over the app.
     * It can take Android seconds more to close the app ([left]). Whoever
     * opens it again before that was away too.
     */
    fun leaving() {
        if (after != null) leftAt = SystemClock.elapsedRealtime()
    }

    /** When the app can't be seen anymore. */
    fun left() {
        if (after == null) return
        leftAt = SystemClock.elapsedRealtime()
        cover()
    }

    /** When the app can be seen again, before it's drawn. */
    fun cameBack() {
        val left = leftAt ?: return
        leftAt = null
        val after = after ?: return uncover()
        val away = SystemClock.elapsedRealtime() - left
        when {
            !isLocked && away < after -> uncover()
            isFetching && away < FETCHING -> mayHaveFetched = true
            else -> lock()
        }
    }

    private fun lock() {
        cover()
        isLocked = true
        channel.invokeMethod("lock", null)
    }

    /** When the phone's own page for its PIN closed. */
    fun onPin(resultCode: Int) {
        asked?.let { answer(it, if (resultCode == Activity.RESULT_OK) UNLOCKED else CANCELLED) }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        asked?.cancel?.cancel()
        asked = null
    }

    /**
     * Has the user show it's them, and answers [result] whether they did.
     * [title] says what for.
     */
    private fun ask(title: String, result: MethodChannel.Result) {
        asked?.let {
            answer(it, CANCELLED)
            it.cancel.cancel()
        }
        val question = Question(result)
        asked = question
        when {
            showsAlarm -> answer(question, CANCELLED)
            !phone.isDeviceSecure -> answer(question, NO_LOCK)
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.R -> askAnyWay(title, question)
            else -> askForPin(title, question)
        }
    }

    /** Asks for a fingerprint or a face, or the phone's PIN, pattern or password. */
    @RequiresApi(Build.VERSION_CODES.R)
    private fun askAnyWay(title: String, question: Question) {
        BiometricPrompt.Builder(activity)
            .setTitle(title)
            .setAllowedAuthenticators(Authenticators.BIOMETRIC_WEAK or Authenticators.DEVICE_CREDENTIAL)
            .setConfirmationRequired(false)
            .build()
            .authenticate(
                question.cancel,
                activity.mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) =
                        answer(question, UNLOCKED)

                    override fun onAuthenticationError(code: Int, message: CharSequence) {
                        when (code) {
                            BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED,
                            BiometricPrompt.BIOMETRIC_ERROR_CANCELED,
                            BiometricPrompt.BIOMETRIC_ERROR_TIMEOUT,
                            -> answer(question, CANCELLED)
                            // Such as a fingerprint reader that broke. The
                            // user mustn't be kept out of their notes.
                            else -> if (asked === question) askForPin(title, question)
                        }
                    }
                },
            )
    }

    /** Asks for the phone's PIN, pattern or password, on a page of the phone's own. */
    private fun askForPin(title: String, question: Question) {
        @Suppress("DEPRECATION")
        val page = phone.createConfirmDeviceCredentialIntent(title, null)
            ?: return answer(question, NO_LOCK)
        try {
            activity.startActivityForResult(page, REQUEST)
        } catch (e: RuntimeException) {
            answer(question, CANCELLED)
        }
    }

    private fun answer(question: Question, answer: String) {
        if (asked !== question) return
        asked = null
        if (answer != CANCELLED) isLocked = false
        question.result.success(answer)
    }

    /** Opens where the user sets a PIN or a fingerprint for the phone. */
    private fun openSettings() {
        for (page in listOf(DevicePolicyManager.ACTION_SET_NEW_PASSWORD, Settings.ACTION_SECURITY_SETTINGS)) {
            try {
                return activity.startActivity(Intent(page))
            } catch (e: RuntimeException) {
                // Not every phone has the first one.
            }
        }
    }

    private fun cover() {
        if (cover != null) return
        cover = View(activity).apply {
            setBackgroundColor(activity.getColor(R.color.start_background))
            // What's under it can't be touched either.
            isClickable = true
            activity.findViewById<ViewGroup>(android.R.id.content).addView(
                this,
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            )
        }
    }

    private fun uncover() {
        cover?.let { (it.parent as? ViewGroup)?.removeView(it) }
        cover = null
    }

    /**
     * While locked, goes before Flutter when the user goes back, as the
     * screens under the lock would take it. On older phones, app.dart does.
     */
    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private fun takeBack(takes: Boolean) {
        val dispatcher = activity.onBackInvokedDispatcher
        if (takes) {
            dispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_OVERLAY, leaves!!)
        } else {
            dispatcher.unregisterOnBackInvokedCallback(leaves!!)
        }
    }

    companion object {
        /** For the phone's own page for its PIN. */
        const val REQUEST = 7607

        /** How long a photo or picking a file may take without locking the app. */
        private const val FETCHING = 5 * 60_000L

        // A PhoneLockAnswer's names.
        private const val UNLOCKED = "unlocked"
        private const val CANCELLED = "cancelled"
        private const val NO_LOCK = "noLock"
    }
}
