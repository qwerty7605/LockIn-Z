package io.github.qwerty7605.lockin_z

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Runs RecordingService for background_recording.dart.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "lockin_z/background_recording",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" ->
                    try {
                        startService(recordingService())
                        result.success(null)
                    } catch (e: RuntimeException) {
                        // Android refuses to start services from the background.
                        result.error("not_started", e.message, null)
                    }
                "stop" -> {
                    stopService(recordingService())
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        // Recording happens in Flutter, which ends with this screen.
        stopService(recordingService())
        super.onDestroy()
    }

    private fun recordingService() = Intent(this, RecordingService::class.java)
}
