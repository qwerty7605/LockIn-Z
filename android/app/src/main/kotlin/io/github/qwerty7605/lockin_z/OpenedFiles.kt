package io.github.qwerty7605.lockin_z

import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Files other apps open or share with this one: a PDF tapped in Gmail,
 * photos shared from Messenger, a notebook file in Files. Copies them into
 * the app, then lets Flutter take them. For opened_files.dart.
 *
 * Nothing about them can be trusted, not even what kind of file they say
 * they are: Flutter finds that out from what's in them.
 */
class OpenedFiles(private val copies: FileCopies) {
    private var channel: MethodChannel? = null

    /** What was sent and Flutter hasn't taken yet, oldest first. */
    private val sent = mutableListOf<Sent>()

    /** What Flutter took last. */
    private var taken: Sent? = null

    /** Flutter's question for the first of [sent] whose files are copied. */
    private var waiting: MethodChannel.Result? = null

    /** What another app sent in one go. */
    private class Sent {
        /** Where the copies are. */
        @Volatile
        var folder: File? = null

        /** Whether nobody waits for the files any more. */
        @Volatile
        var isForgotten = false

        /** What Flutter gets to know; null until the files are copied. */
        var answer: Map<String, Any>? = null
    }

    fun answer(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "lockin_z/opened_files").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> {
                        waiting?.success(null)
                        waiting = result
                        giveFirst()
                    }
                    // The user doesn't want to wait for what isn't here yet.
                    "giveUp" -> {
                        sent.filter { it.answer == null }.forEach(::forget)
                        giveFirst()
                        result.success(null)
                    }
                    "done" -> {
                        taken?.let(::delete)
                        taken = null
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    /**
     * Copies the files [intent] opens or shares with this app, if any. Tells
     * Flutter at once, as that can take minutes: Drive may only fetch them
     * now.
     */
    fun open(intent: Intent?) {
        if (intent == null ||
            intent.action !in OPENING ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        ) {
            return
        }
        val each = Sent()
        sent.add(each)
        channel?.invokeMethod("opened", null)
        copies.make(PURPOSE, {
            each.folder = it
            copyAll(intent, it) { !each.isForgotten }
        }) { answer ->
            if (each.isForgotten) return@make delete(each)
            each.answer = answer.getOrDefault(mapOf("failed" to 1))
            // Nothing in it that this app could have opened.
            if (each.answer?.isEmpty() == true) sent.remove(each)
            // An app that sends files without end can't fill the phone.
            while (sent.size > MOST_SENT) forget(sent.first())
            giveFirst()
        }
    }

    /** Answers [waiting] with the first that's copied, or null if none comes. */
    private fun giveFirst() {
        val result = waiting ?: return
        val first = sent.firstOrNull { it.answer != null }
        if (first == null && sent.isNotEmpty()) return
        waiting = null
        if (first != null) {
            sent.remove(first)
            taken?.let(::delete)
            taken = first
        }
        result.success(first?.answer)
    }

    /** Stops copying [late], if it still is, and deletes the copies. */
    private fun forget(late: Sent) {
        late.isForgotten = true
        sent.remove(late)
        delete(late)
    }

    private fun delete(sent: Sent) {
        sent.folder?.let { copies.delete(PURPOSE, it) }
    }

    /**
     * Copies the files in [intent] into [folder], as long as they're
     * [wanted]. Answers each one's path and name, how many failed, whether
     * that was for lack of room, and how many were left out for being too
     * many; nothing if there were none.
     */
    private fun copyAll(
        intent: Intent,
        folder: File,
        wanted: () -> Boolean,
    ): Map<String, Any> {
        val uris = filesIn(intent)
        if (uris.isEmpty()) return emptyMap()
        val files = mutableListOf<Map<String, String>>()
        var failed = 0
        var noRoom = false
        for ((i, uri) in uris.take(MOST_FILES).withIndex()) {
            if (!wanted()) break
            try {
                // Each in its own folder, as two may have the same name.
                files.add(copies.copy(uri, File(folder, "$i"), nameless(intent.type), wanted))
            } catch (e: Exception) {
                failed++
                if (e is NoRoom) noRoom = true
            }
        }
        return mapOf(
            "files" to files,
            "failed" to failed,
            "noRoom" to noRoom,
            "leftOut" to maxOf(0, uris.size - MOST_FILES),
        )
    }

    /** What a file is called whose app gives it no name. */
    private fun nameless(type: String?) = when {
        type == "application/pdf" -> "Shared PDF.pdf"
        type?.startsWith("image/") == true -> "Shared picture"
        else -> "Shared file"
    }

    /**
     * The files [intent] opens or shares. Not for the main thread: before
     * Android 13, asking for one thing another app sent reads all of it,
     * which may take all memory or never end.
     */
    private fun filesIn(intent: Intent): List<Uri> =
        try {
            // Finds only Android's own classes, not the app's libraries'.
            intent.setExtrasClassLoader(Uri::class.java.classLoader)
            when (intent.action) {
                Intent.ACTION_VIEW -> listOfNotNull(intent.data)
                Intent.ACTION_SEND -> listOfNotNull(one(intent))
                else -> several(intent)
            }
        } catch (e: Throwable) {
            // Not files, but something made to close the app.
            emptyList()
        }

    private fun one(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }

    private fun several(intent: Intent): List<Uri> {
        val files: List<Any?>? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
            }
        // Before Android 13, nothing says that they are what they should be.
        return files.orEmpty().filterIsInstance<Uri>()
    }

    private companion object {
        const val PURPOSE = "opened"
        val OPENING = listOf(Intent.ACTION_VIEW, Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE)

        /** The most files taken in one go. */
        const val MOST_FILES = 50

        /** The most sent in a row that wait for Flutter. */
        const val MOST_SENT = 5
    }
}
