package com.talkbie.app

import android.app.Activity
import android.content.ClipData
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/// Where other apps share to. It shows nothing: it hands what was shared to the app itself and closes. (Android opens this
/// one inside the other app's window; the app opened there would be a second copy of it, using the same encryption keys.)
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) pass(intent)
        finish()
    }

    private fun pass(from: Intent) {
        val app = packageManager.getLaunchIntentForPackage(packageName) ?: return
        app.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        app.putExtra(Shares.SHARED, true)
        app.putExtra(Shares.TEXT, from.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.take(10_000))
        app.putExtra(Shares.TYPE, from.type)
        val files = streams(from)
        if (files.isNotEmpty()) {
            val clip = ClipData.newRawUri("", files.first())
            files.drop(1).forEach { clip.addItem(ClipData.Item(it)) }
            app.clipData = clip
            app.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)   // (the right to read them goes along)
        }
        try {
            startActivity(app)
        } catch (e: SecurityException) {
            // the other app gave no right to read them: the page says the files can't be read
            app.clipData = null
            app.flags = app.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION.inv()
            app.putExtra(Shares.LOST, files.size)
            startActivity(app)
        }
    }

    @Suppress("DEPRECATION")
    private fun streams(i: Intent): List<Uri> = try {
        when (i.action) {
            Intent.ACTION_SEND -> listOfNotNull(i.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
            Intent.ACTION_SEND_MULTIPLE -> i.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.filterNotNull() ?: emptyList()
            else -> emptyList()
        }
    } catch (e: RuntimeException) {
        emptyList()   // (something else under that name)
    }
}

/// What was shared, until the app takes it (lib/services/share_service.dart).
object Shares {
    const val SHARED = "shared"
    const val TEXT = "shared_text"
    const val TYPE = "shared_type"
    const val LOST = "shared_lost"
    private const val MAX = 10
    private const val SIDE = 2048
    private const val MB = 1024L * 1024

    private class Shared(val id: String, val text: String, val type: String?, val files: List<Uri>, val lost: Int)

    private var waiting: Shared? = null

    /// taken: its files are read when the page asks
    private var taken: Shared? = null
    private var dart: MethodChannel? = null
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /// MainActivity was started by ShareActivity
    fun offered(intent: Intent) {
        if (!intent.getBooleanExtra(SHARED, false)) return
        val clip = intent.clipData
        val files = if (clip == null) emptyList() else (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        waiting = Shared(UUID.randomUUID().toString(), intent.getStringExtra(TEXT) ?: "", intent.getStringExtra(TYPE), files, intent.getIntExtra(LOST, 0))
        intent.removeExtra(SHARED)
        intent.clipData = null
        dart?.invokeMethod("shared", null)   // (not there yet: it asks when it has started)
    }

    fun listen(context: Context, e: FlutterEngine) {
        val app = context.applicationContext
        val ch = MethodChannel(e.dartExecutor.binaryMessenger, "talkbie/share")
        dart = ch
        ch.setMethodCallHandler { call, result ->
            val id = call.argument<String>("id")
            when (call.method) {
                "take" -> {
                    val s = waiting
                    waiting = null
                    if (s != null) taken = s
                    result.success(s?.let { mapOf("id" to it.id, "text" to it.text, "files" to it.files.size + it.lost) })
                }
                "files" -> {
                    val s = taken?.takeIf { it.id == id } ?: return@setMethodCallHandler result.success(emptyList<Any>())
                    worker.execute {
                        File(app.cacheDir, "shared").listFiles()?.filter { it.name != s.id }?.forEach { it.deleteRecursively() }   // (left over)
                        val out = s.files.take(MAX).mapIndexed { i, u ->
                            try {
                                read(app, u, s.type, File(app.cacheDir, "shared/${s.id}/$i"))
                            } catch (e: Exception) {
                                emptyMap<String, String>()   // (it can't be read: the page says so)
                            } catch (e: OutOfMemoryError) {
                                emptyMap<String, String>()
                            }
                        }
                        main.post { result.success(out) }
                    }
                }
                "done" -> {
                    if (taken?.id == id) taken = null
                    if (id != null && id.matches(Regex("[0-9a-f-]{36}"))) worker.execute { File(app.cacheDir, "shared/$id").deleteRecursively() }
                    result.success(null)
                }
                "words" -> result.success(null)   // (the iPhone's extension uses them)
                else -> result.notImplemented()
            }
        }
    }

    fun stopListening() {
        dart?.setMethodCallHandler(null)
        dart = null
    }

    /// One file, copied into [dir]: { kind, path, name }.
    private fun read(c: Context, uri: Uri, sharedType: String?, dir: File): Map<String, String> {
        // only what the other app offers: never a path, nor this app's own files (another app must not make us send those)
        require(uri.scheme == ContentResolver.SCHEME_CONTENT)
        val owner = uri.authority?.substringAfterLast('@')?.let { c.packageManager.resolveContentProvider(it, 0) }
        require(owner?.packageName != c.packageName)
        dir.mkdirs()
        val type = c.contentResolver.getType(uri) ?: sharedType ?: ""
        if (type.startsWith("image/")) {
            val out = File(dir, "photo.jpg")
            val b = photo(c, uri, dir)
            out.outputStream().use { b.compress(Bitmap.CompressFormat.JPEG, 85, it) }
            b.recycle()
            return mapOf("kind" to "photo", "path" to out.path, "name" to out.name)
        }
        val video = type.startsWith("video/")
        val name = if (video) "video.mp4" else nameOf(c, uri, type)
        val out = File(dir, name)
        copy(c, uri, out, if (video) 500 * MB else 51 * MB)   // (a video is squeezed after; a document over 50 MB is refused by the page)
        return mapOf("kind" to if (video) "video" else "doc", "path" to out.path, "name" to name)
    }

    private fun copy(c: Context, uri: Uri, out: File, max: Long) {
        c.contentResolver.openInputStream(uri)!!.use { from ->
            out.outputStream().use { to ->
                val buf = ByteArray(64 * 1024)
                var total = 0L
                while (total < max) {
                    val n = from.read(buf)
                    if (n < 0) return
                    to.write(buf, 0, n)
                    total += n
                }
            }
        }
    }

    /// "Invoice.pdf": as the other app names it, without any folder; with the ending of its type when it has none
    private fun nameOf(c: Context, uri: Uri, type: String): String {
        val given = c.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
        val name = (given ?: uri.lastPathSegment ?: "").substringAfterLast('/').replace(Regex("[\\\\/:\\u0000-\\u001f]"), "_").trim('.', ' ').takeLast(120).ifEmpty { "file" }
        if (name.contains('.')) return name
        return MimeTypeMap.getSingleton().getExtensionFromMimeType(type)?.let { "$name.$it" } ?: name
    }

    /// The photo, upright and at most 2048 px; drawn again, so where it was taken doesn't go with it.
    private fun photo(c: Context, uri: Uri, dir: File): Bitmap {
        val raw = File(dir, "raw")
        copy(c, uri, raw, 100 * MB)
        try {
            val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                ImageDecoder.decodeBitmap(ImageDecoder.createSource(raw)) { d, info, _ ->
                    d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                    val scale = SIDE.toFloat() / maxOf(info.size.width, info.size.height)
                    if (scale < 1) d.setTargetSize(maxOf(1, (info.size.width * scale).toInt()), maxOf(1, (info.size.height * scale).toInt()))
                }
            } else {
                old(raw)
            }
            if (!b.hasAlpha()) return b
            // (a JPEG has no see-through parts: white behind them, not black)
            val flat = Bitmap.createBitmap(b.width, b.height, Bitmap.Config.ARGB_8888)
            Canvas(flat).apply { drawColor(Color.WHITE); drawBitmap(b, 0f, 0f, null) }
            b.recycle()
            return flat
        } finally {
            raw.delete()
        }
    }

    /// Android 8 and older
    private fun old(f: File): Bitmap {
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(f.path, o)
        val long = maxOf(o.outWidth, o.outHeight)
        require(long > 0)
        var sample = 1
        while (long / (sample * 2) >= SIDE) sample *= 2
        val b = BitmapFactory.decodeFile(f.path, BitmapFactory.Options().apply { inSampleSize = sample })!!
        val turn = when (ExifInterface(f.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }
        val scale = minOf(1f, SIDE.toFloat() / maxOf(b.width, b.height))
        if (turn == 0f && scale == 1f) return b
        return Bitmap.createBitmap(b, 0, 0, b.width, b.height, Matrix().apply { postScale(scale, scale); postRotate(turn) }, true)
    }
}
