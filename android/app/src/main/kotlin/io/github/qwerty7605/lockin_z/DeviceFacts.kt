package io.github.qwerty7605.lockin_z

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.StatFs
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * What a report of a problem tells about the device, the app's version and
 * how Android closed the app lately, for device_info.dart. None of it comes
 * from the user's notes, and nothing here says whose device it is.
 */
class DeviceFacts(private val context: Context, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "lockin_z/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "facts" -> result.success(facts())
                else -> result.notImplemented()
            }
        }
    }

    private fun facts(): Map<String, Any?> {
        val app = context.packageManager.getPackageInfo(context.packageName, 0)
        val memory = ActivityManager.MemoryInfo()
        context.getSystemService(ActivityManager::class.java).getMemoryInfo(memory)
        return mapOf(
            "version" to app.versionName,
            "build" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                app.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                app.versionCode.toLong()
            },
            "updatedAt" to app.lastUpdateTime,
            "maker" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "android" to Build.VERSION.RELEASE,
            "memory" to memory.totalMem,
            "freeRoom" to StatFs(context.filesDir.path).availableBytes,
            "closings" to closings(),
            "crashes" to Crashes.all(context),
        )
    }

    /**
     * When the app was closed lately, and Android's number for why, the last
     * time first. Android keeps count of it since version 11.
     */
    private fun closings(): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyList()
        return context.getSystemService(ActivityManager::class.java)
            .getHistoricalProcessExitReasons(null, 0, MOST_CLOSINGS)
            .map {
                mapOf(
                    "at" to it.timestamp,
                    "reason" to it.reason,
                    "inUse" to (
                        it.importance <=
                            ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND_SERVICE
                        ),
                )
            }
    }

    private companion object {
        const val MOST_CLOSINGS = 10
    }
}
