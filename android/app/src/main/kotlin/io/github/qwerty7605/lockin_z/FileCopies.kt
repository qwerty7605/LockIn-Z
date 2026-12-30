package io.github.qwerty7605.lockin_z

import android.app.Activity
import android.content.ContentResolver
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.io.IOException
import java.util.UUID
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.SynchronousQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

/** There's too little room on the phone for a copy. */
class NoRoom : IOException("The file is too big")

/** The most copied of one file, and the room always left. */
private const val MOST_COPIED = 16L shl 30
private const val LEFT_FREE = 200L shl 20
private const val COPIED_AT_ONCE = 64 shl 10

/**
 * Copies the file at [uri] to [target], a little at a time, as big ones don't
 * fit in memory whole. Throws [NoRoom] if it's too big. If it fails, or isn't
 * [wanted] any more, nothing is left at [target].
 */
internal fun ContentResolver.copyTo(target: File, uri: Uri, wanted: () -> Boolean = { true }) {
    val input = openInputStream(uri) ?: throw IOException("Can't read $uri")
    try {
        input.use { from ->
            target.outputStream().use { to ->
                val piece = ByteArray(COPIED_AT_ONCE)
                var copied = 0L
                while (true) {
                    val read = from.read(piece)
                    if (read < 0) break
                    if (!wanted()) throw IOException("Not wanted any more")
                    copied += read
                    // Others may be filling the device at the same time.
                    if (copied > MOST_COPIED || target.usableSpace < LEFT_FREE) throw NoRoom()
                    to.write(piece, 0, read)
                }
            }
        }
    } catch (e: Exception) {
        target.delete()
        throw e
    }
}

/**
 * Copies files of other apps into this app's cache, where Flutter can read
 * them. Neither the files nor their names can be trusted: an app could send
 * one that never ends or takes forever, or name it so that it lands
 * somewhere else.
 *
 * Copies are made for a purpose, such as "picked", and used on the main
 * thread only.
 */
class FileCopies(private val activity: Activity) {
    /**
     * Each on a thread of its own, so an app that takes forever keeps no
     * other file waiting.
     */
    private val threads =
        ThreadPoolExecutor(0, MOST_AT_ONCE, 10, TimeUnit.SECONDS, SynchronousQueue())

    /** The folders of finished copies, by purpose, oldest first. */
    private val finished = mutableMapOf<String, MutableList<File>>()

    /**
     * Has [copy] put copies in the new folder it's given, in the background,
     * then gives [done] what it answers.
     */
    fun <T> make(purpose: String, copy: (File) -> T, done: (Result<T>) -> Unit) {
        val folder = File(purposeFolder(purpose), UUID.randomUUID().toString())
        try {
            threads.execute {
                val copies = try {
                    Result.success(copy(folder))
                } catch (e: Exception) {
                    folder.deleteRecursively()
                    Result.failure(e)
                }
                activity.runOnUiThread {
                    if (copies.isSuccess) finished.getOrPut(purpose) { mutableListOf() }.add(folder)
                    done(copies)
                }
            }
        } catch (e: RejectedExecutionException) {
            done(Result.failure(e))
        }
    }

    /**
     * Copies the file another app has at [uri] into [folder], as long as it's
     * [wanted]. Answers its path and name, or [fallback] if it has none. For
     * [make].
     */
    fun copy(
        uri: Uri,
        folder: File,
        fallback: String,
        wanted: () -> Boolean = { true },
    ): Map<String, String> {
        // A path may lead to a file only this app can read.
        if (uri.scheme != "content") throw IOException("Not a file of another app")
        val name = displayName(uri, fallback)
        folder.mkdirs()
        val copy = File(folder, name)
        activity.contentResolver.copyTo(copy, uri, wanted)
        return mapOf("path" to copy.path, "name" to name)
    }

    /** Deletes the finished copies for [purpose], as big ones take room. */
    fun deleteOld(purpose: String) = delete(finished.remove(purpose).orEmpty())

    /** Deletes the finished copies in [folder], made for [purpose]. */
    fun delete(purpose: String, folder: File) {
        finished[purpose]?.remove(folder)
        delete(listOf(folder))
    }

    /** Deletes what's left of the last time the app ran. */
    fun deleteLeft(vararg purposes: String) =
        delete(purposes.flatMap { purposeFolder(it).listFiles().orEmpty().toList() })

    /** Lets copies that aren't finished end, but makes no more. */
    fun close() = threads.shutdown()

    private fun delete(folders: List<File>) {
        if (folders.isNotEmpty()) thread { folders.forEach { it.deleteRecursively() } }
    }

    private fun purposeFolder(purpose: String) = File(activity.cacheDir, purpose)

    /**
     * What the other app calls the file, made safe as a file name, or
     * [fallback] if it gives no name. It can't lead out of the folder it's
     * put in, or hide what kind of file it is.
     */
    private fun displayName(uri: Uri, fallback: String): String {
        val name =
            activity.contentResolver
                .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
                ?: return fallback
        val safe = name.substringAfterLast('/')
            .replace(HIDDEN, "")
            .replace(Regex("[\\\\:*?\"<>|]"), "-")
            .trim()
        return if (safe.isEmpty() || safe.startsWith(".")) fallback else shortName(safe)
    }

    /**
     * [name] with its end cut off, but not its extension, if it's longer than
     * the 255 bytes a file's name can have.
     */
    private fun shortName(name: String): String {
        if (name.length <= LONGEST_NAME && name.toByteArray().size <= LONGEST_NAME) return name
        val dot = name.lastIndexOf('.')
        val extension = if (dot > 0 && name.length - dot <= 10) name.substring(dot) else ""
        var start = name.dropLast(extension.length).take(LONGEST_NAME)
        while ((start + extension).toByteArray().size > LONGEST_NAME ||
            start.last().isHighSurrogate()
        ) {
            start = start.dropLast(1)
        }
        return start.trim() + extension
    }

    private companion object {
        const val MOST_AT_ONCE = 8

        /** The longest name a copy gets, in bytes. */
        const val LONGEST_NAME = 200

        /**
         * What can't be seen in a name, or turns the letters after it around,
         * so that a file looks like one of another kind.
         */
        val HIDDEN = Regex(
            "[\\p{Cc}\\p{Cs}\\u00AD\\u061C\\u180E\\u200B-\\u200F" +
                "\\u2028-\\u202E\\u2060-\\u206F\\uFEFF]",
        )
    }
}
