package io.github.qwerty7605.lockin_z

import android.Manifest
import android.app.UiModeManager
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Intent
import android.content.IntentSender
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.provider.Settings
import android.view.DragEvent
import android.view.View
import android.view.WindowManager
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    /** For opened_files.dart. */
    private var openedFiles: MethodChannel? = null

    /**
     * The path and name of the copy of the last file another app opened with
     * this one, or why there's none, until Flutter takes it.
     */
    private var openedFile: Result<Map<String, String>>? = null

    /** For dropped_images.dart. */
    private var droppedImages: MethodChannel? = null

    /** Whether Flutter takes images dragged in from other apps now. */
    private var acceptingDrops = false

    /** Waits for the user to answer Android's question for a permission. */
    private var askingUser: MethodChannel.Result? = null
    private var picking: MethodChannel.Result? = null

    private val copies = FileCopies(this)

    /** For backup_place.dart. */
    private var pickedFolder: PickedFolder? = null

    /** For wallpapers.dart. */
    private var wallpapers: Wallpapers? = null

    /** For phone_lock.dart. */
    private var lock: AppLock? = null

    /** When the last alarm began that this screen made way for. */
    private var alarmSeen = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        val sent = takeOut(intent)
        // A recreated activity gets the intent it was started with again,
        // whose file was taken already.
        if (savedInstanceState == null) {
            // They were used then, and big PDFs take room.
            copies.deleteLeft("opened", "picked", "dropped", "pasted")
            open(sent)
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

    override fun onStart() {
        super.onStart()
        lock?.cameBack()
    }

    /**
     * Shows the alarm that rings, if one does, to whoever opens the app to
     * stop it: not every phone puts it in sight.
     */
    override fun onResume() {
        super.onResume()
        lock?.resumed()
        val began = Alarms(this).ringing().firstOrNull()?.at ?: return
        if (began == alarmSeen) return
        alarmSeen = began
        lock?.showsAlarm = true
        startActivity(Intent(this, AlarmActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    override fun onUserLeaveHint() {
        lock?.leaving()
        super.onUserLeaveHint()
    }

    override fun onPause() {
        lock?.paused()
        super.onPause()
    }

    override fun onStop() {
        lock?.left()
        super.onStop()
    }

    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        lock?.opens(requestCode)
        super.startActivityForResult(intent, requestCode, options)
    }

    override fun startIntentSenderForResult(
        intent: IntentSender,
        requestCode: Int,
        fillInIntent: Intent?,
        flagsMask: Int,
        flagsValues: Int,
        extraFlags: Int,
        options: Bundle?,
    ) {
        lock?.opens(requestCode)
        super.startIntentSenderForResult(
            intent, requestCode, fillInIntent, flagsMask, flagsValues, extraFlags, options,
        )
    }

    /**
     * Has the strip behind the phone's Back, Home and Recents turn dark or
     * light with the app (see "setDark"). Flutter colors it on older phones
     * (see app.dart), but from Android 15 on leaves it as the app started.
     */
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            @Suppress("DEPRECATION")
            window.navigationBarColor = getColor(R.color.start_background)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.plugins.add(WebPageGuard())
        flutterEngine.plugins.add(AlarmCalls())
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
        // For start_screen.dart. Android keeps it for the next start.
        MethodChannel(messenger, "lockin_z/start_screen").setMethodCallHandler { call, result ->
            when (call.method) {
                "setDark" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        getSystemService(UiModeManager::class.java).setApplicationNightMode(
                            when (call.arguments) {
                                "always" -> UiModeManager.MODE_NIGHT_YES
                                "withPhone" -> UiModeManager.MODE_NIGHT_AUTO
                                else -> UiModeManager.MODE_NIGHT_NO
                            },
                        )
                    }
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
        pickedFolder = PickedFolder(this, messenger)
        wallpapers = Wallpapers(this, messenger)
        lock = AppLock(this, messenger)
        PhoneKeyboard(this, messenger)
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
        lock?.openedAnew()
        val sent = takeOut(intent)
        super.onNewIntent(intent)
        open(sent)
    }

    /**
     * Takes everything another app put in [intent] out of it, unread, and
     * returns a copy that still has it. Any app can open this one with
     * anything in there: what has Flutter start with something else than
     * the app's first screen, or what closes or hangs the app as soon as
     * it's read. Only [fileIn] needs any of it.
     */
    private fun takeOut(intent: Intent?): Intent? {
        val sent = intent?.let(::Intent)
        intent?.replaceExtras(null as Bundle?)
        return sent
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
        if (requestCode == PickedFolder.REQUEST) {
            pickedFolder?.onPicked(resultCode, data)
            return
        }
        if (requestCode == AppLock.REQUEST) {
            lock?.onPin(resultCode)
            return
        }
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

    /** Copies the picked files, and answers their paths and names. */
    private fun copyPicked(uris: List<Uri>, result: MethodChannel.Result) {
        copies.deleteOld("picked")
        copies.make("picked", { folder ->
            // Each in its own folder, as two may have the same name.
            uris.mapIndexed { i, uri -> copies.copy(uri, File(folder, "$i"), fallback = "File") }
        }) { files ->
            files.fold(result::success) { result.error("not_picked", it.message, null) }
        }
    }

    override fun onDestroy() {
        // Recording happens in Flutter, which ends with this screen.
        stopService(recordingService())
        copies.close()
        pickedFolder?.close()
        wallpapers?.close()
        lock?.close()
        super.onDestroy()
    }

    /**
     * Takes images dragged in from another app, such as a Smart Select
     * capture in split screen, while Flutter accepts them and the app isn't
     * locked. Anything else shows it can't be dropped here.
     */
    private fun onDrag(event: DragEvent): Boolean =
        when (event.action) {
            DragEvent.ACTION_DRAG_STARTED ->
                acceptingDrops && lock?.isLocked != true &&
                    event.clipDescription?.hasMimeType("image/*") == true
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
     * Copies the dropped images, then tells Flutter where they were dropped,
     * in pixels from the top-left corner of its view.
     */
    private fun takeDrop(event: DragEvent): Boolean {
        val clip = event.clipData ?: return false
        val uris = (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        if (uris.isEmpty()) return false
        // Lets this app read what the other app shared, until released.
        val permissions = requestDragAndDropPermissions(event)
        val x = event.x.toDouble()
        val y = event.y.toDouble()
        copies.deleteOld("dropped")
        copies.make("dropped", { folder ->
            val images = mutableListOf<Map<String, String>>()
            var failed = 0
            for ((i, uri) in uris.withIndex()) {
                try {
                    // Another item of the drop, such as text, isn't an image.
                    val type = contentResolver.getType(uri)
                    if (type != null && !type.startsWith("image/")) continue
                    // Each in its own folder, as two may have the same name.
                    images.add(copies.copy(uri, File(folder, "$i"), fallback = "Image"))
                } catch (e: Exception) {
                    failed++
                }
            }
            mapOf("x" to x, "y" to y, "images" to images, "failed" to failed)
        }) { drop ->
            permissions?.release()
            val none = mapOf("x" to x, "y" to y, "images" to emptyList<Any>(), "failed" to uris.size)
            droppedImages?.invokeMethod("dropped", drop.getOrDefault(none))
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
     * Select, and answers its path and name; null if the clipboard holds no
     * picture.
     */
    private fun readClipboardImage(result: MethodChannel.Result) {
        val clipboard = getSystemService(ClipboardManager::class.java) ?: return result.success(null)
        // Reading what's on the clipboard shows a notice, so text isn't read.
        val description = clipboard.primaryClipDescription ?: return result.success(null)
        if (!mayHoldImage(description)) return result.success(null)
        val clip = clipboard.primaryClip ?: return result.success(null)
        val uris = (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        copies.deleteOld("pasted")
        copies.make("pasted", { folder ->
            // The other app may take forever to say what kind of file it is.
            val image = uris.firstOrNull { uri ->
                if (uri.scheme != "content") return@firstOrNull false
                val type = try {
                    contentResolver.getType(uri)
                } catch (e: Exception) {
                    null
                }
                type?.startsWith("image/") ?: description.hasMimeType("image/*")
            }
            image?.let { copies.copy(it, folder, fallback = "Pasted image") }
        }) { image ->
            image.fold(result::success) { result.error("not_pasted", it.message, null) }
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

    /**
     * The file [sent] opens or shares with this app, if any. Not for the
     * main thread: before Android 13, asking for one thing another app sent
     * reads all of it, which may take all memory or never end.
     */
    private fun fileIn(sent: Intent): Uri? {
        val file = if (sent.action == Intent.ACTION_VIEW) {
            sent.data
        } else {
            try {
                // Finds only Android's own classes, not the app's libraries'.
                sent.setExtrasClassLoader(Uri::class.java.classLoader)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    sent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    sent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            } catch (e: Throwable) {
                // Not a file, but something made to close the app.
                null
            }
        }
        return file?.takeIf { it.scheme == "content" }
    }

    /**
     * Copies the file [sent] opens or shares with this app, if any, then
     * tells Flutter it's there.
     */
    private fun open(sent: Intent?) {
        if (sent == null ||
            sent.action !in listOf(Intent.ACTION_VIEW, Intent.ACTION_SEND) ||
            sent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        ) {
            return
        }
        copies.make("opened", {
            copies.copy(fileIn(sent) ?: throw NoFile(), it, fallback = "Notebook.lockinz")
        }) { file ->
            if (file.exceptionOrNull() is NoFile) return@make
            openedFile = file
            openedFiles?.invokeMethod("opened", null)
        }
    }

    /** What another app sent has no file this one can open. */
    private class NoFile : Exception()

    /**
     * Answers the path and name of the opened file's copy; null if there's
     * none, or not yet.
     */
    private fun takeOpenedFile(result: MethodChannel.Result) {
        val file = openedFile ?: return result.success(null)
        openedFile = null
        // Flutter takes one once it's done with the one before.
        if (file.isSuccess) copies.deleteOld("opened", keep = 1)
        file.fold(result::success) { result.error("not_opened", it.message, null) }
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
