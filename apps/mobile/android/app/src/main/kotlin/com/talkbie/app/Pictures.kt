package com.talkbie.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import kotlin.math.max

/// Pictures as JPEG, smaller when asked (lib/services/oc_pictures.dart).
object Pictures {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    @Suppress("UNUSED_PARAMETER")
    fun listen(context: Context, e: FlutterEngine) {
        MethodChannel(e.dartExecutor.binaryMessenger, "talkbie/pictures").setMethodCallHandler { call, result ->
            if (call.method != "jpeg") return@setMethodCallHandler result.notImplemented()
            val bytes = call.argument<ByteArray>("bytes") ?: return@setMethodCallHandler result.success(null)
            val side = call.argument<Int>("side") ?: 2048
            val quality = call.argument<Int>("quality") ?: 85
            worker.execute {
                val out = try {
                    jpeg(bytes, side.coerceIn(16, 4096), quality.coerceIn(1, 100))
                } catch (x: Exception) {
                    null
                } catch (x: OutOfMemoryError) {
                    null
                }
                main.post { result.success(out) }
            }
        }
    }

    private fun jpeg(bytes: ByteArray, side: Int, quality: Int): ByteArray? {
        val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, size)
        val longest = max(size.outWidth, size.outHeight)
        if (longest <= 0) return null
        // (read at a half, a quarter… while that is still big enough: a big photo doesn't fill the memory)
        var part = 1
        while (longest / (part * 2) >= side) part *= 2
        val read = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = part }) ?: return null
        val turn = Matrix()
        val scale = side.toFloat() / max(read.width, read.height)
        if (scale < 1f) turn.postScale(scale, scale)
        when (try { ExifInterface(ByteArrayInputStream(bytes)).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1) } catch (x: Exception) { 1 }) {
            2 -> turn.postScale(-1f, 1f)
            3 -> turn.postRotate(180f)
            4 -> turn.postScale(1f, -1f)
            5 -> { turn.postRotate(90f); turn.postScale(-1f, 1f) }
            6 -> turn.postRotate(90f)
            7 -> { turn.postRotate(270f); turn.postScale(-1f, 1f) }
            8 -> turn.postRotate(270f)
        }
        var b = if (turn.isIdentity) read else Bitmap.createBitmap(read, 0, 0, read.width, read.height, turn, true)
        if (b.hasAlpha()) {
            // (JPEG has no see-through: white behind it, not black)
            val flat = Bitmap.createBitmap(b.width, b.height, Bitmap.Config.ARGB_8888)
            Canvas(flat).apply { drawColor(Color.WHITE); drawBitmap(b, 0f, 0f, null) }
            b = flat
        }
        val out = ByteArrayOutputStream()
        b.compress(Bitmap.CompressFormat.JPEG, quality, out)
        return out.toByteArray()
    }
}
