package com.talkbie.app

import android.annotation.TargetApi
import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.speech.ModelDownloadListener
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.FileInputStream
import java.nio.ByteOrder
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import kotlin.concurrent.thread

/// A voice message as text, written by this phone itself (lib/services/voice_text_service.dart). Android 13 and newer, with
/// the on-device recogniser only (`createOnDeviceSpeechRecognizer`): the recording never leaves the phone.
object VoiceText {
    private const val RATE = 16_000
    private val main = Handler(Looper.getMainLooper())
    private var reading: Read? = null

    fun listen(context: Context, e: FlutterEngine) {
        val app = context.applicationContext
        MethodChannel(e.dartExecutor.binaryMessenger, "talkbie/voice_text").setMethodCallHandler { call, result ->
            val lang = call.argument<String>("lang") ?: ""
            if (Build.VERSION.SDK_INT < 33 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(app)) {
                return@setMethodCallHandler if (call.method == "languages") result.success(emptyList<Any>()) else result.error("language", null, null)
            }
            when (call.method) {
                "languages" -> languages(app, call.argument<String>("locale") ?: "en", result)
                "download" -> download(app, lang, result)
                "read" -> {
                    reading?.finish(null, "failed")   // (one at a time; the app waits its turn)
                    reading = Read(app, call.argument<String>("path") ?: "", lang, call.argument<Double>("seconds") ?: 0.0, result).also { it.start() }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ask(lang: String) = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
        .putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)

    /// one per language: a ready one first, then this phone's own region
    @TargetApi(33)
    private fun languages(app: Context, locale: String, result: MethodChannel.Result) {
        val r = SpeechRecognizer.createOnDeviceSpeechRecognizer(app)
        val once = AtomicBoolean(false)
        fun answer(list: List<Any>) {
            if (!once.compareAndSet(false, true)) return
            r.destroy()
            result.success(list)
        }
        r.checkRecognitionSupport(ask("en-US"), app.mainExecutor, object : RecognitionSupportCallback {
            override fun onSupportResult(s: RecognitionSupport) {
                val names = Locale.forLanguageTag(locale)
                val list = app.resources.configuration.locales
                val mine = (0 until list.size()).map { list.get(it).toLanguageTag() }
                val ready = s.installedOnDeviceLanguages.toSet()
                val all = (s.installedOnDeviceLanguages + s.pendingOnDeviceLanguages + s.supportedOnDeviceLanguages).distinct()
                val first = mine + listOf("en-US", "fr-FR", "es-ES", "pt-BR", "de-DE")
                answer(all.groupBy { Locale.forLanguageTag(it).language }.values.map { same ->
                    val tag = same.minWith(compareBy({ it !in ready }, { first.indexOf(it).let { i -> if (i < 0) first.size else i } }, { it }))
                    mapOf("tag" to tag, "name" to Locale.forLanguageTag(tag).getDisplayLanguage(names), "ready" to (tag in ready))
                })
            }

            override fun onError(error: Int) = answer(emptyList())
        })
        main.postDelayed({ answer(emptyList()) }, 10_000)
    }

    /// The phone gets a language, once: "ready", or "later" when it does so in its own time.
    @TargetApi(33)
    private fun download(app: Context, lang: String, result: MethodChannel.Result) {
        val r = SpeechRecognizer.createOnDeviceSpeechRecognizer(app)
        val once = AtomicBoolean(false)
        fun answer(what: String) {
            if (!once.compareAndSet(false, true)) return
            r.destroy()
            if (what == "failed") result.error(what, null, null) else result.success(what)
        }
        if (Build.VERSION.SDK_INT < 34) {
            r.triggerModelDownload(ask(lang))
            main.postDelayed({ answer("later") }, 1_000)   // (Android 13 doesn't say when it is done)
            return
        }
        r.triggerModelDownload(ask(lang), app.mainExecutor, object : ModelDownloadListener {
            override fun onProgress(completedPercent: Int) {}
            override fun onSuccess() = answer("ready")
            override fun onScheduled() = answer("later")
            override fun onError(error: Int) = answer("failed")
        })
        main.postDelayed({ answer("later") }, 180_000)
    }

    /// One voice message: its sound, as the recogniser wants it, goes through a pipe.
    @TargetApi(33)
    private class Read(val app: Context, val path: String, val lang: String, val seconds: Double, val result: MethodChannel.Result) : RecognitionListener {
        private var r: SpeechRecognizer? = null
        private var out: ParcelFileDescriptor? = null
        private var sound: ParcelFileDescriptor? = null
        private val written = AtomicLong(0)
        private var total = 0
        private val parts = mutableListOf<String>()
        private var over = false

        fun start() {
            thread(name = "voice-text") {
                val pcm = try {
                    decode(path)
                } catch (e: Exception) {
                    null
                }
                main.post { if (!over) { if (pcm == null || pcm.isEmpty()) finish(null, "failed") else listen(pcm) } }
            }
            main.postDelayed({ finish(null, "failed") }, 45_000 + (seconds * 2_000).toLong())   // (one that never answers)
        }

        private fun listen(pcm: ByteArray) {
            val (read, write) = ParcelFileDescriptor.createPipe()
            sound = read
            out = write
            total = pcm.size
            val rec = SpeechRecognizer.createOnDeviceSpeechRecognizer(app)
            r = rec
            rec.setRecognitionListener(this)
            rec.startListening(
                ask(lang)
                    .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, read)
                    .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                    .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
                    .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, RATE)
                    // (listen to the end of the message, not to the first pause)
                    .putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_AUDIO_SOURCE)
                    .putExtra(RecognizerIntent.EXTRA_ENABLE_FORMATTING, RecognizerIntent.FORMATTING_OPTIMIZE_QUALITY)
                    .putExtra(RecognizerIntent.EXTRA_MASK_OFFENSIVE_WORDS, false),
            )
            thread(name = "voice-text-sound") {
                try {
                    ParcelFileDescriptor.AutoCloseOutputStream(write).use { o ->
                        var i = 0
                        while (i < pcm.size) {
                            val n = minOf(4096, pcm.size - i)
                            o.write(pcm, i, n)
                            i += n
                            written.addAndGet(n.toLong())
                        }
                    }
                } catch (e: Exception) {
                    // (nobody listens any more)
                }
            }
        }

        /// A recogniser that doesn't know the pipe would open the microphone instead (Android's documentation): nothing
        /// taken from the pipe soon after it started means that, and it is stopped at once.
        override fun onReadyForSpeech(params: Bundle?) {
            main.postDelayed({ if (!over && taken() <= 0) finish(null, "language") }, 1_500)
        }

        private fun taken(): Long = try {
            written.get() - FileInputStream(sound!!.fileDescriptor).available()
        } catch (e: Exception) {
            1   // (closed: it was read)
        }

        override fun onSegmentResults(segmentResults: Bundle) = add(segmentResults)
        override fun onEndOfSegmentedSession() = finish(parts.joinToString(" "))

        /// one answer for all of it; before the sound was through, the rest is missing: the dots say so
        override fun onResults(results: Bundle?) {
            results?.let(::add)
            val text = parts.joinToString(" ")
            finish(if (text.isNotEmpty() && taken() < total - RATE) "$text…" else text)
        }

        private fun add(b: Bundle) {
            b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim()?.takeIf { it.isNotEmpty() }?.let { parts.add(it) }
        }

        override fun onError(error: Int) = when {
            parts.isNotEmpty() -> finish(parts.joinToString(" "))
            else -> finish(null, when (error) {
                SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "none"
                SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "download"
                SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED -> "language"
                SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "denied"
                else -> "failed"
            })
        }

        fun finish(text: String?, error: String? = null) {
            if (over) return
            over = true
            if (reading === this) reading = null
            r?.cancel()
            r?.destroy()
            // (the reading end first: a writer still waiting then stops)
            try { sound?.close() } catch (e: Exception) {}
            try { out?.close() } catch (e: Exception) {}
            if (error != null) result.error(error, null, null) else result.success(text ?: "")
        }

        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onPartialResults(partialResults: Bundle?) {}
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }

    /// The sound of the file as 16-bit mono at 16 kHz, with a second of silence after it (the last word is then heard whole).
    private fun decode(path: String): ByteArray {
        val x = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            x.setDataSource(path)
            val track = (0 until x.trackCount).first { x.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true }
            x.selectTrack(track)
            val format = x.getTrackFormat(track)
            val c = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
            codec = c
            c.configure(format, null, null, 0)
            c.start()
            val sound = Resampler(format.getInteger(MediaFormat.KEY_SAMPLE_RATE), format.getInteger(MediaFormat.KEY_CHANNEL_COUNT), RATE)
            val info = MediaCodec.BufferInfo()
            var fed = false
            var idle = 0
            while (idle < 500) {
                if (!fed) {
                    val i = c.dequeueInputBuffer(10_000)
                    if (i >= 0) {
                        val n = x.readSampleData(c.getInputBuffer(i)!!, 0)
                        if (n < 0) {
                            c.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            fed = true
                        } else {
                            c.queueInputBuffer(i, 0, n, x.sampleTime, 0)
                            x.advance()
                        }
                    }
                }
                val o = c.dequeueOutputBuffer(info, 10_000)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val f = c.outputFormat
                    sound.from(f.getInteger(MediaFormat.KEY_SAMPLE_RATE), f.getInteger(MediaFormat.KEY_CHANNEL_COUNT))
                } else if (o >= 0) {
                    idle = 0
                    val b = c.getOutputBuffer(o)!!.order(ByteOrder.nativeOrder())
                    b.position(info.offset)
                    b.limit(info.offset + info.size)
                    val s = b.asShortBuffer()
                    ShortArray(s.remaining()).also { s.get(it); sound.add(it) }
                    c.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return sound.end()
                } else {
                    idle++
                }
            }
            throw IllegalStateException("the decoder stopped")
        } finally {
            try { codec?.stop() } catch (e: Exception) {}
            codec?.release()
            x.release()
        }
    }
}

/// Sound of any rate and number of channels, as 16-bit little-endian mono at [to]: each sample is the mean of what it
/// covers (no whistling from high notes when the rate goes down).
class Resampler(private var rate: Int, private var channels: Int, private val to: Int) {
    private val out = ByteArrayOutputStream()
    private var sum = 0.0
    private var count = 0
    private var at = 0L
    private var last = 0

    fun from(rate: Int, channels: Int) {
        this.rate = rate
        this.channels = channels
    }

    fun add(s: ShortArray) {
        var i = 0
        while (i + channels <= s.size) {
            var v = 0
            for (c in 0 until channels) v += s[i + c]
            i += channels
            sum += v.toDouble() / channels
            count++
            at += to
            if (at < rate) continue
            last = Math.round(sum / count).toInt()
            sum = 0.0
            count = 0
            while (at >= rate) {
                write(last)
                at -= rate
            }
        }
    }

    private fun write(v: Int) {
        out.write(v and 0xFF)
        out.write(v shr 8 and 0xFF)
    }

    fun end(): ByteArray {
        if (out.size() == 0) return ByteArray(0)
        out.write(ByteArray(to * 2))
        return out.toByteArray()
    }
}
