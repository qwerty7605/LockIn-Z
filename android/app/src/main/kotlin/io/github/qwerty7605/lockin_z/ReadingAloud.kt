package io.github.qwerty7605.lockin_z

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Reads text aloud with the phone's own voice, for phone_voice.dart. The
 * voice is only started when something is to be read, and only voices that
 * work without internet are used, so no words leave the phone.
 */
class ReadingAloud(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "lockin_z/reading_aloud")
    private val main = Handler(Looper.getMainLooper())
    private var voice: TextToSpeech? = null

    /** Whether [voice] is ready: null until that's known. */
    private var isReady: Boolean? = null
    private val waiting = mutableListOf<() -> Unit>()

    /** What's being read, until the voice says it's done. */
    private var reading: MethodCall? = null
    private var quietChecks = 0
    private var isSecondTry = false

    /**
     * Sees whether the voice still reads. Android can close or update the
     * voice's own app in the middle of a sentence, which then never ends:
     * that sentence is read again by a new voice, once.
     */
    private val check = object : Runnable {
        override fun run() {
            val call = reading ?: return
            quietChecks = if (voice?.isSpeaking == true) 0 else quietChecks + 1
            if (quietChecks < 2) {
                main.postDelayed(this, CHECK_EVERY)
                return
            }
            reading = null
            if (isSecondTry) {
                isSecondTry = false
                return tell("failed", call.argument<Int>("id"))
            }
            isSecondTry = true
            forgetVoice()
            whenReady { ready ->
                // Paused meanwhile, or something else is to be read.
                if (!isSecondTry) return@whenReady
                if (!ready || !speak(call)) tell("failed", call.argument<Int>("id"))
            }
        }
    }

    init {
        open = this
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "languages" -> whenReady { result.success(if (it) languages() else emptyList<String>()) }
                "speak" -> {
                    isSecondTry = false
                    whenReady { ready -> result.success(ready && speak(call)) }
                }
                "stop" -> {
                    isSecondTry = false
                    isDone()
                    voice?.stop()
                    result.success(null)
                }
                // Keeps reading with the screen off: see ReadingService.kt.
                "keepOn" -> {
                    keepOn(call.arguments == true)
                    result.success(null)
                }
                "letGo" -> {
                    context.stopService(Intent(context, ReadingService::class.java))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Tells the app that [event] happened, such as Pause being tapped. */
    fun tell(event: String, id: Int? = null) {
        main.post { channel.invokeMethod(event, id) }
    }

    private fun isDone(id: String? = null) {
        if (id != null && id != reading?.argument<Int>("id")?.toString()) return
        reading = null
        main.removeCallbacks(check)
    }

    private fun forgetVoice() {
        voice?.shutdown()
        voice = null
        isReady = null
    }

    private fun whenReady(work: (Boolean) -> Unit) {
        isReady?.let { return work(it) }
        waiting.add { work(isReady == true) }
        if (voice != null) return
        voice = TextToSpeech(context) { status ->
            main.post {
                val ready = status == TextToSpeech.SUCCESS
                if (ready) voice?.setOnUtteranceProgressListener(listener)
                isReady = ready
                waiting.toList().also { waiting.clear() }.forEach { it() }
                // Tried again next time: a voice may be installed by then.
                if (!ready) forgetVoice()
            }
        }
    }

    private val listener = object : UtteranceProgressListener() {
        override fun onStart(id: String) = Unit

        override fun onDone(id: String) = ended("done", id)

        @Deprecated("Deprecated in Java")
        override fun onError(id: String) = ended("failed", id)

        override fun onError(id: String, errorCode: Int) = ended("failed", id)

        // Not on the app's own thread.
        private fun ended(event: String, id: String) {
            main.post { isDone(id) }
            tell(event, id.toIntOrNull())
        }
    }

    /** The languages it can read now without internet, as tags like "en-US". */
    private fun languages(): List<String> = try {
        voice!!.voices.orEmpty()
            .filter { !it.isNetworkConnectionRequired && !it.features.contains(NOT_INSTALLED) }
            .map { it.locale.toLanguageTag() }
            .distinct()
    } catch (e: RuntimeException) {
        // Some phones' own voices answer with null or fail.
        emptyList()
    }

    /** False if it can't be read. */
    private fun speak(call: MethodCall): Boolean {
        val voice = voice ?: return false
        val locale = call.argument<String>("language")?.let(Locale::forLanguageTag) ?: Locale.getDefault()
        return try {
            if (!pick(voice, locale) && !pick(voice, Locale.US)) return false
            voice.setSpeechRate(call.argument<Double>("speed")!!.toFloat())
            val text = call.argument<String>("text")!!.take(TextToSpeech.getMaxSpeechInputLength())
            val id = call.argument<Int>("id")!!.toString()
            if (voice.speak(text, TextToSpeech.QUEUE_FLUSH, Bundle(), id) != TextToSpeech.SUCCESS) return false
            reading = call
            quietChecks = 0
            main.removeCallbacks(check)
            main.postDelayed(check, CHECK_EVERY)
            true
        } catch (e: RuntimeException) {
            false
        }
    }

    /** Has it speak like [locale], with a voice that's on the phone. */
    private fun pick(voice: TextToSpeech, locale: Locale): Boolean {
        if (voice.voice?.let { it.locale == locale && !it.isNetworkConnectionRequired } == true) return true
        if (voice.setLanguage(locale) < TextToSpeech.LANG_AVAILABLE) return false
        if (voice.voice?.isNetworkConnectionRequired != true) return true
        val onPhone = voice.voices.orEmpty().filter {
            it.locale.language == locale.language &&
                !it.isNetworkConnectionRequired &&
                !it.features.contains(NOT_INSTALLED)
        }
        val best = onPhone.firstOrNull { it.locale.country == locale.country } ?: onPhone.firstOrNull()
        return best != null && voice.setVoice(best) == TextToSpeech.SUCCESS
    }

    private fun keepOn(isReading: Boolean) {
        try {
            context.startService(
                Intent(context, ReadingService::class.java).putExtra(ReadingService.EXTRA_READING, isReading),
            )
        } catch (e: IllegalStateException) {
            // The app left the screen just now: it reads while Android lets it.
        }
    }

    fun close() {
        if (open === this) open = null
        channel.setMethodCallHandler(null)
        isDone()
        voice?.stop()
        forgetVoice()
        context.stopService(Intent(context, ReadingService::class.java))
    }

    companion object {
        private const val CHECK_EVERY = 3000L
        private const val NOT_INSTALLED = TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED

        /** The one of the app that's open, for ReadingService. */
        var open: ReadingAloud? = null
            private set
    }
}
