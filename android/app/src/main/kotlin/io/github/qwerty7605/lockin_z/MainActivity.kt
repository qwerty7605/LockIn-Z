package io.github.qwerty7605.lockin_z

import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    /** For opened_files.dart. */
    private var openedFiles: MethodChannel? = null

    /** The file another app opened with this one, until Flutter takes it. */
    private var openedFile: Uri? = null

    private val copying: ExecutorService = Executors.newSingleThreadExecutor()

    override fun onCreate(savedInstanceState: Bundle?) {
        // A recreated activity gets the intent it was started with again,
        // whose file was taken already.
        if (savedInstanceState == null) openedFile = fileIn(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // Runs RecordingService for background_recording.dart.
        MethodChannel(messenger, "lockin_z/background_recording").setMethodCallHandler { call, result ->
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
        // For network_status.dart.
        MethodChannel(messenger, "lockin_z/network").setMethodCallHandler { call, result ->
            when (call.method) {
                "isUnmetered" -> result.success(isUnmetered())
                else -> result.notImplemented()
            }
        }
        openedFiles =
            MethodChannel(messenger, "lockin_z/opened_files").apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "take" -> takeOpenedFile(result)
                        else -> result.notImplemented()
                    }
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val file = fileIn(intent) ?: return
        openedFile = file
        openedFiles?.invokeMethod("opened", null)
    }

    override fun onDestroy() {
        // Recording happens in Flutter, which ends with this screen.
        stopService(recordingService())
        copying.shutdown()
        super.onDestroy()
    }

    /** Whether the device is online on a network that doesn't charge by the megabyte. */
    private fun isUnmetered(): Boolean {
        val connectivity = getSystemService(ConnectivityManager::class.java) ?: return false
        val network = connectivity.activeNetwork ?: return false
        val capabilities = connectivity.getNetworkCapabilities(network) ?: return false
        return capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
    }

    /** The file [intent] opens or shares with this app, if any. */
    private fun fileIn(intent: Intent?): Uri? {
        if (intent == null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        ) {
            return null
        }
        return when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            else -> null
        }?.takeIf { it.scheme == "content" }
    }

    /**
     * Copies the opened file into the app's cache, where Flutter can read
     * it, and answers its path and name; null if there's none.
     */
    private fun takeOpenedFile(result: MethodChannel.Result) {
        val uri = openedFile ?: return result.success(null)
        openedFile = null
        copying.execute {
            try {
                val name = displayName(uri)
                val folder = File(cacheDir, "opened").apply {
                    deleteRecursively()
                    mkdirs()
                }
                val copy = File(folder, name)
                val input = contentResolver.openInputStream(uri) ?: error("Can't read $uri")
                input.use { from -> copy.outputStream().use { from.copyTo(it) } }
                runOnUiThread { result.success(mapOf("path" to copy.path, "name" to name)) }
            } catch (e: Exception) {
                runOnUiThread { result.error("not_opened", e.message, null) }
            }
        }
    }

    /** What the other app calls the file, made safe as a file name. */
    private fun displayName(uri: Uri): String {
        val name =
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
        val safe = name?.substringAfterLast('/')?.replace(Regex("[\\\\:*?\"<>|\\x00-\\x1F]"), "-")?.trim()
        return if (safe.isNullOrEmpty() || safe.startsWith(".")) "Notebook.lockinz" else safe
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
