package io.github.qwerty7605.lockin_z

import android.Manifest
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.DragEvent
import android.view.View
import android.view.WindowManager
import android.webkit.MimeTypeMap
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

    /** For dropped_images.dart. */
    private var droppedImages: MethodChannel? = null

    /** Whether Flutter takes images dragged in from other apps now. */
    private var acceptingDrops = false

    /** Waits for the user to answer Android's question for a permission. */
    private var askingUser: MethodChannel.Result? = null
    private var picking: MethodChannel.Result? = null

    private val copying: ExecutorService = Executors.newSingleThreadExecutor()

    override fun onCreate(savedInstanceState: Bundle?) {
        // A recreated activity gets the intent it was started with again,
        // whose file was taken already.
        if (savedInstanceState == null) {
            openedFile = fileIn(intent)
            // Files picked last time were used then; big PDFs take room.
            copying.execute { File(cacheDir, "picked").deleteRecursively() }
        }
        super.onCreate(savedInstanceState)
        val flutterView = findViewById<View>(FLUTTER_VIEW_ID) ?: return
        // Flutter has no drag and drop of its own on Android.
        flutterView.setOnDragListener { _, event -> onDrag(event) }
        // Android frames what a keyboard types in, here the whole app.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            flutterView.defaultFocusHighlightEnabled = false
        }
    }

    /**
     * Has Flutter get a keyboard's keys from the start. In an app opened by
     * touch, Android drops them until something is typed, so shortcuts such
     * as Ctrl+Z did nothing.
     */
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && currentFocus == null) {
            findViewById<View>(FLUTTER_VIEW_ID)?.requestFocus()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.plugins.add(WebPageGuard())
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
        // For device_permissions.dart.
        MethodChannel(messenger, "lockin_z/permissions").setMethodCallHandler { call, result ->
            when (call.method) {
                "requestNotifications" ->
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        request(Manifest.permission.POST_NOTIFICATIONS, result)
                    } else {
                        result.success(null)
                    }
                "requestFiles" ->
                    if (maySaveFiles()) {
                        result.success(null)
                    } else {
                        request(Manifest.permission.WRITE_EXTERNAL_STORAGE, result)
                    }
                "openSettings" -> {
                    startActivity(
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null),
                        ),
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        // For phone_folder.dart.
        MethodChannel(messenger, "lockin_z/phone_folder").setMethodCallHandler { call, result ->
            when (call.method) {
                "documents" -> result.success(documentsFolder())
                "freeBytes" -> result.success(
                    StatFs(Environment.getExternalStorageDirectory().path).availableBytes,
                )
                else -> result.notImplemented()
            }
        }
        // For screen_awake.dart.
        MethodChannel(messenger, "lockin_z/screen").setMethodCallHandler { call, result ->
            when (call.method) {
                "keepOn" -> {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        // For call_status.dart.
        MethodChannel(messenger, "lockin_z/calls").setMethodCallHandler { call, result ->
            when (call.method) {
                "isOnCall" -> result.success(isOnCall())
                else -> result.notImplemented()
            }
        }
        droppedImages =
            MethodChannel(messenger, "lockin_z/dropped_images").apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "accept" -> {
                            acceptingDrops = call.arguments as Boolean
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        // For android_file_picker.dart.
        MethodChannel(messenger, "lockin_z/picked_files").setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pickFiles(
                    mimeTypes = call.argument<List<String>>("mimeTypes").orEmpty(),
                    extensions = call.argument<List<String>>("extensions").orEmpty(),
                    multiple = call.argument<Boolean>("multiple") ?: false,
                    result = result,
                )
                else -> result.notImplemented()
            }
        }
        // For phone_clipboard.dart.
        MethodChannel(messenger, "lockin_z/clipboard").setMethodCallHandler { call, result ->
            when (call.method) {
                "readImage" -> readClipboardImage(result)
                "copiedAt" -> result.success(clipboardCopiedAt())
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

    /**
     * Has Android ask the user for [permission], unless they already
     * answered, and answers [result] when they have.
     */
    private fun request(permission: String, result: MethodChannel.Result) {
        askingUser = result
        requestPermissions(arrayOf(permission), PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        // Plugins ask too, with their own numbers.
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST) return
        askingUser?.success(null)
        askingUser = null
    }

    /**
     * Has the user pick files of [mimeTypes], or with [extensions], or any
     * file if neither is given, and answers [result] with copies once they
     * have.
     */
    private fun pickFiles(
        mimeTypes: List<String>,
        extensions: List<String>,
        multiple: Boolean,
        result: MethodChannel.Result,
    ) {
        if (picking != null) return result.error("busy", "Already picking files", null)
        val map = MimeTypeMap.getSingleton()
        val types = (mimeTypes + extensions.mapNotNull { map.getMimeTypeFromExtension(it) }).toSet()
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = types.singleOrNull() ?: "*/*"
            if (types.size > 1) putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
        }
        picking = result
        try {
            startActivityForResult(intent, PICK_REQUEST)
        } catch (e: Exception) {
            picking = null
            result.error("not_picked", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        // Plugins ask too, with their own numbers.
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_REQUEST) return
        val result = picking ?: return
        picking = null
        val clip = data?.clipData
        val uris = when {
            resultCode != RESULT_OK || data == null -> emptyList()
            clip != null -> (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
            else -> listOfNotNull(data.data)
        }
        if (uris.isEmpty()) return result.success(emptyList<Map<String, String>>())
        copyPicked(uris, result)
    }

    /**
     * Copies the picked files into the app's cache, where Flutter can read
     * them, a little at a time, as big ones don't fit in memory whole. Answers
     * their paths and names.
     */
    private fun copyPicked(uris: List<Uri>, result: MethodChannel.Result) {
        copying.execute {
            try {
                val folder = File(cacheDir, "picked").apply {
                    deleteRecursively()
                    mkdirs()
                }
                val files = uris.mapIndexed { i, uri ->
                    val name = displayName(uri, fallback = "File")
                    // Each in its own folder, as two may have the same name.
                    val copy = File(File(folder, "$i").apply { mkdirs() }, name)
                    val input = contentResolver.openInputStream(uri) ?: error("Can't read $uri")
                    input.use { from -> copy.outputStream().use { from.copyTo(it) } }
                    mapOf("path" to copy.path, "name" to name)
                }
                runOnUiThread { result.success(files) }
            } catch (e: Exception) {
                runOnUiThread { result.error("not_picked", e.message, null) }
            }
        }
    }

    override fun onDestroy() {
        // Recording happens in Flutter, which ends with this screen.
        stopService(recordingService())
        copying.shutdown()
        super.onDestroy()
    }

    /**
     * Takes images dragged in from another app, such as a Smart Select
     * capture in split screen, while Flutter accepts them. Anything else
     * shows it can't be dropped here.
     */
    private fun onDrag(event: DragEvent): Boolean =
        when (event.action) {
            DragEvent.ACTION_DRAG_STARTED ->
                acceptingDrops && event.clipDescription?.hasMimeType("image/*") == true
            DragEvent.ACTION_DRAG_ENTERED -> {
                droppedImages?.invokeMethod("hovering", true)
                true
            }
            DragEvent.ACTION_DRAG_EXITED, DragEvent.ACTION_DRAG_ENDED -> {
                droppedImages?.invokeMethod("hovering", false)
                true
            }
            DragEvent.ACTION_DROP -> takeDrop(event)
            else -> true
        }

    /**
     * Copies the dropped images into the app's cache, where Flutter can read
     * them, then tells Flutter where they were dropped, in pixels from the
     * top-left corner of its view.
     */
    private fun takeDrop(event: DragEvent): Boolean {
        val clip = event.clipData ?: return false
        val uris = (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        if (uris.isEmpty()) return false
        // Lets this app read what the other app shared, until released.
        val permissions = requestDragAndDropPermissions(event)
        val x = event.x.toDouble()
        val y = event.y.toDouble()
        copying.execute {
            val images = mutableListOf<Map<String, String>>()
            var failed = 0
            val folder = File(cacheDir, "dropped").apply {
                deleteRecursively()
                mkdirs()
            }
            for ((i, uri) in uris.withIndex()) {
                try {
                    // Another item of the drop, such as text, isn't an image.
                    val type = contentResolver.getType(uri)
                    if (type != null && !type.startsWith("image/")) continue
                    val name = displayName(uri, fallback = "Image")
                    // Each in its own folder, as two may have the same name.
                    val copy = File(File(folder, "$i").apply { mkdirs() }, name)
                    val input = contentResolver.openInputStream(uri) ?: error("Can't read $uri")
                    input.use { from -> copy.outputStream().use { from.copyTo(it) } }
                    images.add(mapOf("path" to copy.path, "name" to name))
                } catch (e: Exception) {
                    failed++
                }
            }
            runOnUiThread {
                permissions?.release()
                droppedImages?.invokeMethod(
                    "dropped",
                    mapOf("x" to x, "y" to y, "images" to images, "failed" to failed),
                )
            }
        }
        return true
    }

    /**
     * Whether what's on the clipboard may be a picture. Reading it shows the
     * user a notice; asking only this doesn't.
     */
    private fun mayHoldImage(description: ClipDescription) =
        description.hasMimeType("image/*") ||
            description.hasMimeType(ClipDescription.MIMETYPE_TEXT_URILIST)

    /**
     * When the picture or text on the clipboard was copied, in milliseconds
     * since 1970; null if there's neither, or before Android 8.
     */
    private fun clipboardCopiedAt(): Long? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        val description =
            getSystemService(ClipboardManager::class.java)?.primaryClipDescription ?: return null
        val canPaste = mayHoldImage(description) || description.hasMimeType("text/*")
        return if (canPaste) description.timestamp else null
    }

    /**
     * Copies the picture on the clipboard, such as one copied with Smart
     * Select, into the app's cache, where Flutter can read it, and answers
     * its path and name; null if the clipboard holds no picture.
     */
    private fun readClipboardImage(result: MethodChannel.Result) {
        val clipboard = getSystemService(ClipboardManager::class.java) ?: return result.success(null)
        // Reading what's on the clipboard shows a notice, so text isn't read.
        val description = clipboard.primaryClipDescription ?: return result.success(null)
        if (!mayHoldImage(description)) return result.success(null)
        val clip = clipboard.primaryClip ?: return result.success(null)
        val uri =
            (0 until clip.itemCount)
                .mapNotNull { clip.getItemAt(it).uri }
                .firstOrNull { uri ->
                    if (uri.scheme != "content") return@firstOrNull false
                    val type = try {
                        contentResolver.getType(uri)
                    } catch (e: Exception) {
                        null
                    }
                    type?.startsWith("image/") ?: description.hasMimeType("image/*")
                }
                ?: return result.success(null)
        copying.execute {
            try {
                val name = displayName(uri, fallback = "Pasted image")
                val folder = File(cacheDir, "pasted").apply {
                    deleteRecursively()
                    mkdirs()
                }
                val copy = File(folder, name)
                val input = contentResolver.openInputStream(uri) ?: error("Can't read $uri")
                input.use { from -> copy.outputStream().use { from.copyTo(it) } }
                runOnUiThread { result.success(mapOf("path" to copy.path, "name" to name)) }
            } catch (e: Exception) {
                runOnUiThread { result.error("not_pasted", e.message, null) }
            }
        }
    }

    /** Whether the device is online on a network that doesn't charge by the megabyte. */
    private fun isUnmetered(): Boolean {
        val connectivity = getSystemService(ConnectivityManager::class.java) ?: return false
        val network = connectivity.activeNetwork ?: return false
        val capabilities = connectivity.getNetworkCapabilities(network) ?: return false
        return capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
    }

    /**
     * The device's own Documents folder; null while the app may not keep
     * files there, or the storage isn't there.
     */
    private fun documentsFolder(): String? {
        if (!maySaveFiles() ||
            Environment.getExternalStorageState() != Environment.MEDIA_MOUNTED
        ) {
            return null
        }
        return Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS).path
    }

    /**
     * Whether the app may keep files in the device's own folders. Since
     * Android 11 any app may, for files it makes itself.
     */
    private fun maySaveFiles(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ||
            checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED

    /** Whether a call is on, in the phone app or another one, such as Messenger. */
    private fun isOnCall(): Boolean =
        when (getSystemService(AudioManager::class.java)?.mode) {
            AudioManager.MODE_IN_CALL, AudioManager.MODE_IN_COMMUNICATION -> true
            else -> false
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

    /**
     * What the other app calls the file, made safe as a file name, or
     * [fallback] if it gives no name.
     */
    private fun displayName(uri: Uri, fallback: String = "Notebook.lockinz"): String {
        val name =
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
        val safe = name?.substringAfterLast('/')?.replace(Regex("[\\\\:*?\"<>|\\x00-\\x1F]"), "-")?.trim()
        return if (safe.isNullOrEmpty() || safe.startsWith(".")) fallback else safe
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

    private companion object {
        const val PERMISSION_REQUEST = 1
        const val PICK_REQUEST = 7605
    }
}
