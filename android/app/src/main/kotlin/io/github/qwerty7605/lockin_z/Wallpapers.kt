package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.app.WallpaperManager
import android.os.Build
import android.util.DisplayMetrics
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/**
 * Puts a picture behind the phone's lock screen and home screen, for
 * wallpapers.dart. The app can't see the wallpaper that's there now.
 */
class Wallpapers(private val activity: Activity, messenger: BinaryMessenger) {
    /** Setting one takes the phone a second or more. */
    private val thread = Executors.newSingleThreadExecutor()

    private val phone = WallpaperManager.getInstance(activity)

    init {
        MethodChannel(messenger, "lockin_z/wallpapers").setMethodCallHandler { call, result ->
            when (call.method) {
                "screen" -> result.success(if (maySet()) screen() else null)
                "set" -> set(
                    call.argument<ByteArray>("picture")!!,
                    home = call.argument<Boolean>("home") == true,
                    lock = call.argument<Boolean>("lock") == true,
                    result,
                )
                else -> result.notImplemented()
            }
        }
    }

    /** Whether the phone has wallpapers, and lets apps change them. */
    private fun maySet() = phone.isWallpaperSupported && phone.isSetWallpaperAllowed

    /** How wide and high the whole screen is, in pixels, as it's held now. */
    private fun screen(): List<Int> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = activity.windowManager.maximumWindowMetrics.bounds
            return listOf(bounds.width(), bounds.height())
        }
        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        activity.windowManager.defaultDisplay.getRealMetrics(metrics)
        return listOf(metrics.widthPixels, metrics.heightPixels)
    }

    /**
     * Puts the PNG [picture] behind the [home] screen, the [lock] screen or
     * both, and answers [result] a WallpaperAnswer's name.
     */
    private fun set(
        picture: ByteArray,
        home: Boolean,
        lock: Boolean,
        result: MethodChannel.Result,
    ) {
        // Each by itself, as some phones only do the first of two asked for
        // together.
        val places = listOfNotNull(
            WallpaperManager.FLAG_SYSTEM.takeIf { home },
            WallpaperManager.FLAG_LOCK.takeIf { lock },
        )
        try {
            thread.execute {
                val answer = try {
                    val taken = places.all { place ->
                        // Not for Android's backups on Google's servers,
                        // which this app keeps out of in general.
                        phone.setStream(picture.inputStream(), null, false, place) != 0
                    }
                    when {
                        // Without one of its own, the lock screen shows the
                        // home screen's.
                        !taken || (lock && phone.getWallpaperId(WallpaperManager.FLAG_LOCK) < 0) ->
                            "refused"
                        lock && Build.MANUFACTURER.lowercase() in OWN_LOCK_SCREENS -> "maybeSet"
                        else -> "set"
                    }
                } catch (e: Exception) {
                    "refused"
                }
                activity.runOnUiThread { result.success(answer) }
            }
        } catch (e: RejectedExecutionException) {
            result.success("refused")
        }
    }

    fun close() = thread.shutdown()

    private companion object {
        /**
         * Makers whose phones may show a picture of their own on the lock
         * screen, whatever apps say, such as one that changes every day.
         */
        val OWN_LOCK_SCREENS = setOf("xiaomi", "redmi", "poco", "oppo", "oneplus", "realme", "vivo")
    }
}
