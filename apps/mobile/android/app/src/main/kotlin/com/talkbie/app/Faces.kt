package com.talkbie.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin

/// People's and groups' pictures in notifications: the photo, round, else the initials on their colours, as in the app
/// (lib/ui/widgets/common/oc_avatar.dart). Photos are kept in the phone's cache, by address: a new photo has a new one.
object Faces {
    /// the app's colour (lib/ui/common/theme: the default look's action)
    const val BRAND = 0xFF1F7A3D.toInt()

    /// in a notification
    private const val SIZE = 128

    /// on the page of a call that rings (Rings.kt)
    const val BIG = 432
    private const val MAX_BYTES = 6_000_000
    private const val KEPT = 200
    private val worker = Executors.newCachedThreadPool()
    private val gradient = Regex("^linear-gradient\\((\\d{1,3})deg, (#[0-9a-fA-F]{6}), (#[0-9a-fA-F]{6})\\)$")

    /// Gets the photos that aren't on the phone yet; [done] (main thread) after a few seconds at most, also without them.
    fun fetch(c: Context, urls: List<String?>, size: Int = SIZE, done: () -> Unit) {
        val missing = urls.filterNotNull().distinct().filter { it.startsWith("https://") || it.startsWith("http://") }.filter { !file(c, it, size).exists() }
        val main = Handler(Looper.getMainLooper())
        if (missing.isEmpty()) return done()
        var said = false
        val once = Runnable {
            if (!said) {
                said = true
                done()
            }
        }
        main.postDelayed(once, 4_000)
        worker.execute {
            for (u in missing) runCatching { load(c, u, size) }
            main.post(once)
        }
    }

    /// The picture of [name], from what the phone has.
    fun of(c: Context, url: String?, tint: String?, name: String, size: Int = SIZE): Bitmap {
        if (url != null) file(c, url, size).takeIf { it.exists() }?.let { f ->
            BitmapFactory.decodeFile(f.path)?.let { return it }
            f.delete()
        }
        return initials(name, tint, size)
    }

    private fun hash(url: String) = MessageDigest.getInstance("SHA-256").digest(url.toByteArray()).joinToString("") { "%02x".format(it) }

    private fun file(c: Context, url: String, size: Int): File = File(File(c.cacheDir, "faces"), hash(url) + (if (size == SIZE) "" else "-$size") + ".png")

    /// the photo as the app itself keeps it (lib/services/picture_service.dart): no download, also without a network
    private fun kept(c: Context, url: String): ByteArray? = File(File(c.cacheDir, "oc-faces"), hash(url)).takeIf { it.exists() }?.readBytes()?.takeIf { it.isNotEmpty() }

    private fun load(c: Context, url: String, side: Int) {
        val bytes = kept(c, url) ?: download(url) ?: return
        val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, size)
        val o = BitmapFactory.Options()
        while (minOf(size.outWidth, size.outHeight) / (o.inSampleSize.coerceAtLeast(1) * 2) >= side) o.inSampleSize = o.inSampleSize.coerceAtLeast(1) * 2
        val photo = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, o) ?: return
        val f = file(c, url, side)
        f.parentFile?.mkdirs()
        // (written beside, then moved: a half one is never read)
        val part = File(f.path + ".part")
        part.outputStream().use { round(photo, side).compress(Bitmap.CompressFormat.PNG, 100, it) }
        part.renameTo(f)
        f.parentFile?.listFiles()?.sortedByDescending { it.lastModified() }?.drop(KEPT)?.forEach { it.delete() }
    }

    private fun download(url: String): ByteArray? {
        val con = URL(url).openConnection() as HttpURLConnection
        con.connectTimeout = 3_000
        con.readTimeout = 3_000
        return try {
            if (con.responseCode != 200 || con.contentLength > MAX_BYTES) null else con.inputStream.use { it.readNBytesUpTo(MAX_BYTES) }
        } finally {
            con.disconnect()
        }
    }

    /// the whole answer, or null when it is bigger than [most]
    private fun java.io.InputStream.readNBytesUpTo(most: Int): ByteArray? {
        val out = java.io.ByteArrayOutputStream()
        val buf = ByteArray(16_384)
        while (true) {
            val n = read(buf)
            if (n < 0) return out.toByteArray()
            out.write(buf, 0, n)
            if (out.size() > most) return null
        }
    }

    private fun round(photo: Bitmap, side: Int): Bitmap {
        val out = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
        val k = max(side / photo.width.toFloat(), side / photo.height.toFloat())
        val shader = BitmapShader(photo, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
        shader.setLocalMatrix(Matrix().apply {
            setScale(k, k)
            postTranslate((side - photo.width * k) / 2, (side - photo.height * k) / 2)
        })
        Canvas(out).drawCircle(side / 2f, side / 2f, side / 2f, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { this.shader = shader })
        return out
    }

    private fun initials(name: String, tint: String?, side: Int): Bitmap {
        val out = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
        val half = side / 2f
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = BRAND }
        tint?.let { gradient.find(it) }?.let { m ->
            val (deg, a, b) = m.destructured
            val rad = Math.toRadians(deg.toDouble())   // (CSS: 0deg goes up, 90deg to the right)
            val x = (sin(rad) * half).toFloat()
            val y = (-cos(rad) * half).toFloat()
            p.shader = LinearGradient(half - x, half - y, half + x, half + y, Color.parseColor(a), Color.parseColor(b), Shader.TileMode.CLAMP)
        }
        val canvas = Canvas(out)
        canvas.drawCircle(half, half, half, p)
        val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = side * .36f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        canvas.drawText(letters(name), half, half - (text.ascent() + text.descent()) / 2, text)
        return out
    }

    /// OcFormat.initials: first and last word's first letter, or the first two of a single word
    private fun letters(name: String): String {
        val parts = name.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
        fun first(s: String, n: Int) = s.codePoints().limit(n.toLong()).toArray().joinToString("") { String(Character.toChars(it)) }
        return when (parts.size) {
            0 -> "?"
            1 -> first(parts[0], 2)
            else -> first(parts.first(), 1) + first(parts.last(), 1)
        }.uppercase()
    }
}
