package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/**
 * Reads a folder the user picks on Android's own screen for it, for
 * backup_place.dart. It's how the app gets back to files it made before it
 * was deleted and installed again, or that came from another phone.
 *
 * Picking lets the app read that folder and no other, until the phone
 * restarts. The app only ever reads it.
 *
 * Another app may have made the folder and what's in it, so neither how many
 * files there are nor their names can be trusted.
 */
class PickedFolder(private val activity: Activity, messenger: BinaryMessenger) {
    /** One thread, as files are read one after the other. */
    private val thread =
        ThreadPoolExecutor(1, 1, 10, TimeUnit.SECONDS, LinkedBlockingQueue())
            .apply { allowCoreThreadTimeOut(true) }

    private var picking: MethodChannel.Result? = null

    /**
     * What's in each folder looked in, by Android's ID for it, as asking
     * takes a while. Used on [thread] only.
     */
    private val listed = mutableMapOf<Uri, List<Entry>>()

    private class Entry(
        val id: String,
        val name: String,
        val isFolder: Boolean,
        val size: Long,
        val modified: Long,
    )

    init {
        MethodChannel(messenger, "lockin_z/picked_folder").setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pick(call.argument<String>("start")!!, result)
                "list" -> answer(result) {
                    list(folder(call.argument<String>("folder")!!), call.argument<String>("path")!!)
                }
                "copy" -> answer(result) {
                    copy(
                        folder(call.argument<String>("folder")!!),
                        call.argument<String>("path")!!,
                        File(call.argument<String>("target")!!),
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Has [work] done in the background, and [result] told what it gives. */
    private fun answer(result: MethodChannel.Result, work: () -> Any?) {
        try {
            thread.execute {
                val answer = runCatching(work)
                activity.runOnUiThread {
                    answer.fold(result::success) {
                        result.error(if (it is NoRoom) "full" else "not_read", it.message, null)
                    }
                }
            }
        } catch (e: RejectedExecutionException) {
            result.error("not_read", e.message, null)
        }
    }

    /**
     * Has the user pick a folder, starting at [start] on the phone's own
     * storage where Android can, and answers [result] what it's called, or
     * null if they didn't.
     */
    private fun pick(start: String, result: MethodChannel.Result) {
        if (picking != null) return result.error("busy", "Already picking a folder", null)
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            intent.putExtra(
                DocumentsContract.EXTRA_INITIAL_URI,
                DocumentsContract.buildDocumentUri(PHONE_STORAGE, "primary:$start"),
            )
        }
        picking = result
        try {
            activity.startActivityForResult(intent, REQUEST)
        } catch (e: Exception) {
            // Some phones have no screen for it.
            picking = null
            result.error("not_picked", e.message, null)
        }
    }

    /** Takes what the user picked, for MainActivity's onActivityResult. */
    fun onPicked(resultCode: Int, data: Intent?) {
        val result = picking ?: return
        picking = null
        val folder = data?.data.takeIf { resultCode == Activity.RESULT_OK }
        // It may have changed since it was last picked.
        answer(result) {
            listed.clear()
            folder?.toString()
        }
    }

    fun close() = thread.shutdown()

    /** The folder [pick] answered as [id]. */
    private fun folder(id: String): Uri =
        Uri.parse(id).also {
            require(it.scheme == "content" && DocumentsContract.isTreeUri(it)) { "Not a folder" }
        }

    /** The files in the folder at [path] in [folder], none if there's none. */
    private fun list(folder: Uri, path: String): List<Map<String, Any>> {
        val inside = find(folder, path)?.takeIf { it.isFolder } ?: return emptyList()
        return entriesIn(folder, inside.id).filter { !it.isFolder }.map {
            mapOf("name" to it.name, "size" to it.size, "modified" to it.modified)
        }
    }

    /**
     * Copies the file at [path] in [folder] to [target]. Answers false if
     * there's none.
     */
    private fun copy(folder: Uri, path: String, target: File): Boolean {
        val file = find(folder, path)?.takeIf { !it.isFolder } ?: return false
        activity.contentResolver.copyTo(
            target,
            DocumentsContract.buildDocumentUriUsingTree(folder, file.id),
        )
        return true
    }

    /**
     * What's at [path] in [folder], or the folder itself if that's empty.
     * It's found by name from one folder to the next, so it can't be
     * anywhere else.
     */
    private fun find(folder: Uri, path: String): Entry? {
        var found = Entry(DocumentsContract.getTreeDocumentId(folder), "", true, 0, 0)
        if (path.isEmpty()) return found
        for (name in path.split('/')) {
            if (!found.isFolder) return null
            val entries = entriesIn(folder, found.id)
            // Android's storage sees no difference between upper and lower
            // case, so what was saved as one may be there as the other.
            found = entries.firstOrNull { it.name == name }
                ?: entries.firstOrNull { it.name.equals(name, ignoreCase = true) }
                ?: return null
        }
        return found
    }

    private fun entriesIn(folder: Uri, id: String): List<Entry> {
        val inside = DocumentsContract.buildChildDocumentsUriUsingTree(folder, id)
        return listed.getOrPut(inside) {
            val columns = arrayOf(
                Document.COLUMN_DOCUMENT_ID,
                Document.COLUMN_DISPLAY_NAME,
                Document.COLUMN_MIME_TYPE,
                Document.COLUMN_SIZE,
                Document.COLUMN_LAST_MODIFIED,
            )
            val entries = mutableListOf<Entry>()
            activity.contentResolver.query(inside, columns, null, null, null)?.use {
                while (entries.size < MOST_LISTED && it.moveToNext()) {
                    entries.add(
                        Entry(
                            id = it.getString(0) ?: continue,
                            name = it.getString(1) ?: continue,
                            isFolder = it.getString(2) == Document.MIME_TYPE_DIR,
                            size = it.getLong(3),
                            modified = it.getLong(4),
                        ),
                    )
                }
            }
            entries
        }
    }

    companion object {
        /** What MainActivity gets the picked folder under. */
        const val REQUEST = 7606

        /** Android's own app for what's on the phone. */
        private const val PHONE_STORAGE = "com.android.externalstorage.documents"

        /** The most files and folders taken from one folder. */
        private const val MOST_LISTED = 20_000
    }
}
