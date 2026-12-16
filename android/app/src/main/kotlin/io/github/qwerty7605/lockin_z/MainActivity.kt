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
                "start", "resume" -> startRecordingService(paused = false, result)
                "pause" -> startRecordingService(paused = true, result)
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

    /** Starts the service, or tells it whether recording is paused. */
    private fun startRecordingService(paused: Boolean, result: MethodChannel.Result) {
        try {
            startService(recordingService().putExtra(RecordingService.EXTRA_PAUSED, paused))
            result.success(null)
        } catch (e: RuntimeException) {
            // Android refuses to start services from the background.
            result.error("not_started", e.message, null)
        }
    }

    private fun recordingService() = Intent(this, RecordingService::class.java)
}
