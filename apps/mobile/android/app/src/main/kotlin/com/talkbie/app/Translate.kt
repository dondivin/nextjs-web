package com.talkbie.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.nl.languageid.LanguageIdentification
import com.google.mlkit.nl.languageid.LanguageIdentificationOptions
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.TranslateRemoteModel
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.TranslatorOptions
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

/// A message in another language, translated by this phone itself (lib/services/translate_service.dart; Google's ML Kit, which
/// works on the phone): the message never leaves it. A language is downloaded once, after the person said yes (Dart asks).
object Translate {
    /// about what one language weighs (ML Kit's documentation)
    private const val MB = 30
    private val main = Handler(Looper.getMainLooper())

    fun listen(context: Context, e: FlutterEngine) {
        MethodChannel(e.dartExecutor.binaryMessenger, "talkbie/translate").setMethodCallHandler { call, result ->
            val names = Locale.forLanguageTag(call.argument<String>("locale") ?: "en")
            val to = call.argument<String>("to") ?: ""
            val from = call.argument<String>("from")
            when (call.method) {
                "languages" -> here { ready ->
                    result.success(TranslateLanguage.getAllLanguages().map { mapOf("code" to it, "name" to name(it, names), "ready" to (it in ready)) })
                }
                "translate" -> {
                    val text = call.argument<String>("text") ?: ""
                    if (from != null) translate(text, from, to, names, result) else guess(text) { translate(text, it, to, names, result) }
                }
                "download" -> download(from ?: "", to, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun name(code: String, names: Locale) = Locale.forLanguageTag(code).getDisplayLanguage(names).ifEmpty { code }

    /// the languages already on this phone (English always is)
    private fun here(answer: (Set<String>) -> Unit) {
        RemoteModelManager.getInstance().getDownloadedModels(TranslateRemoteModel::class.java)
            .addOnSuccessListener { l -> answer(l.map { it.language }.toSet() + TranslateLanguage.ENGLISH) }
            .addOnFailureListener { answer(setOf(TranslateLanguage.ENGLISH)) }
    }

    /// The language of a message, or null when it isn't sure: short words ("ok", "haha") look like anything.
    private fun guess(text: String, answer: (String?) -> Unit) {
        val id = LanguageIdentification.getClient(LanguageIdentificationOptions.Builder().setConfidenceThreshold(0.6f).build())
        id.identifyLanguage(text)
            .addOnSuccessListener { answer(if (it == "und" || it.endsWith("-Latn")) null else it) }
            .addOnFailureListener { answer(null) }
            .addOnCompleteListener { id.close() }
    }

    private fun translate(text: String, from: String?, to: String, names: Locale, result: MethodChannel.Result) {
        if (from == null) return result.error("unknown", null, null)
        val a = TranslateLanguage.fromLanguageTag(from)
        val b = TranslateLanguage.fromLanguageTag(to)
        if (a == null || b == null) return result.error("cant", null, name(if (a == null) from else to, names))
        if (a == b) return result.error("same", null, name(a, names))
        here { ready ->
            val missing = listOf(a, b).count { it !in ready }
            if (missing > 0) return@here result.error("download", null, mapOf("from" to a, "name" to name(a, names), "mb" to missing * MB))
            val t = Translation.getClient(TranslatorOptions.Builder().setSourceLanguage(a).setTargetLanguage(b).build())
            t.translate(text)
                .addOnSuccessListener { result.success(mapOf("text" to it, "from" to a, "name" to name(a, names))) }
                .addOnFailureListener { result.error("failed", null, null) }
                .addOnCompleteListener { t.close() }
        }
    }

    private fun download(from: String, to: String, result: MethodChannel.Result) {
        val a = TranslateLanguage.fromLanguageTag(from)
        val b = TranslateLanguage.fromLanguageTag(to)
        if (a == null || b == null) return result.error("failed", null, null)
        val t = Translation.getClient(TranslatorOptions.Builder().setSourceLanguage(a).setTargetLanguage(b).build())
        val once = AtomicBoolean(false)
        fun answer(ok: Boolean) {
            if (!once.compareAndSet(false, true)) return
            t.close()
            if (ok) result.success(null) else result.error("failed", null, null)
        }
        t.downloadModelIfNeeded(DownloadConditions.Builder().build()).addOnSuccessListener { answer(true) }.addOnFailureListener { answer(false) }
        main.postDelayed({ answer(false) }, 300_000)   // (no internet: it would wait for ever)
    }
}
