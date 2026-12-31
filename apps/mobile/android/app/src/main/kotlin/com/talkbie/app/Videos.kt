package com.talkbie.app

import android.content.Context
import android.media.MediaFormat
import com.otaliastudios.transcoder.Transcoder
import com.otaliastudios.transcoder.TranscoderListener
import com.otaliastudios.transcoder.common.TrackStatus
import com.otaliastudios.transcoder.source.ClipDataSource
import com.otaliastudios.transcoder.source.FilePathDataSource
import com.otaliastudios.transcoder.strategy.DefaultAudioStrategy
import com.otaliastudios.transcoder.strategy.DefaultVideoStrategy
import com.otaliastudios.transcoder.strategy.RemoveTrackStrategy
import com.otaliastudios.transcoder.strategy.TrackStrategy
import com.otaliastudios.transcoder.validator.WriteAlwaysValidator
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Future

/// A part of a video, with its sound or without, made smaller in the same go (lib/services/oc_videos.dart). `video_compress` can't:
/// it takes the length asked for as what to leave out at the end.
object Videos {
    private var going: Future<Void>? = null

    fun listen(context: Context, e: FlutterEngine) {
        val channel = MethodChannel(e.dartExecutor.binaryMessenger, "talkbie/videos")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "stop" -> {
                    going?.cancel(true)
                    result.success(null)
                }
                "cut" -> {
                    val path = call.argument<String>("path")
                    val from = call.argument<Double>("from") ?: 0.0
                    val to = call.argument<Double>("to") ?: 0.0
                    if (path == null || to <= from) return@setMethodCallHandler result.success(null)
                    val out = File(context.cacheDir, "cut-${UUID.randomUUID()}.mp4")
                    fun end(made: Boolean) {
                        going = null
                        if (!made) out.delete()
                        result.success(if (made) mapOf("path" to out.path, "small" to true) else null)
                    }
                    try {
                        going = cut(path, from, to, call.argument<Boolean>("mute") ?: false, out, object : TranscoderListener {
                            override fun onTranscodeProgress(progress: Double) = channel.invokeMethod("part", progress)
                            override fun onTranscodeCompleted(successCode: Int) = end(true)
                            override fun onTranscodeCanceled() = end(false)
                            override fun onTranscodeFailed(exception: Throwable) = end(false)
                        })
                    } catch (x: Exception) {
                        end(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /// [from] and [to] in seconds
    private fun cut(path: String, from: Double, to: Double, mute: Boolean, out: File, listener: TranscoderListener): Future<Void> =
        Transcoder.into(out.path)
            .addDataSource(ClipDataSource(FilePathDataSource(path), (from * 1_000_000).toLong(), (to * 1_000_000).toLong()))
            .setVideoTrackStrategy(Fresh(DefaultVideoStrategy.atMost(640).build()))   // (as video_compress's medium quality)
            .setAudioTrackStrategy(if (mute) RemoveTrackStrategy() else DefaultAudioStrategy.builder().channels(DefaultAudioStrategy.CHANNELS_AS_INPUT).sampleRate(DefaultAudioStrategy.SAMPLE_RATE_AS_INPUT).build())
            .setValidator(WriteAlwaysValidator())
            .setListener(listener)
            .transcode()

    /// Always written again. A video that is small already would be copied as it is, and a copy can only start at one of its
    /// whole pictures: up to a few seconds before the place chosen. (Two inputs are never copied, so it is told twice.)
    private class Fresh(private val by: TrackStrategy) : TrackStrategy {
        override fun createOutputFormat(inputFormats: MutableList<MediaFormat>, outputFormat: MediaFormat): TrackStatus =
            by.createOutputFormat(if (inputFormats.size == 1) (inputFormats + inputFormats).toMutableList() else inputFormats, outputFormat)
    }
}
