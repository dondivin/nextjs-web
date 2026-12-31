import AVFoundation
import Flutter

/// A part of a video, with its sound or without (lib/services/oc_videos.dart). Nothing is written again: the frames are copied, so
/// it takes a moment even for a long one; `video_compress` makes the result smaller after that (its own cutting doesn't work:
/// it forgets the part asked for when the sound is kept).
final class Videos {
  static let shared = Videos()

  func listen(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "talkbie/videos", binaryMessenger: messenger).setMethodCallHandler { call, result in
      guard call.method == "cut" else { return result(FlutterMethodNotImplemented) }
      let a = call.arguments as? [String: Any]
      guard let path = a?["path"] as? String, let from = a?["from"] as? Double, let to = a?["to"] as? Double, to > from else { return result(nil) }
      Videos.cut(URL(fileURLWithPath: path), from: from, to: to, mute: a?["mute"] as? Bool ?? false) { out in
        DispatchQueue.main.async { result(out.map { ["path": $0.path, "small": false] }) }
      }
    }
  }

  /// [from] and [to] in seconds
  static func cut(_ url: URL, from: Double, to: Double, mute: Bool, done: @escaping (URL?) -> Void) {
    let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
    asset.loadValuesAsynchronously(forKeys: ["tracks", "duration"]) {
      let whole = CMTimeRange(start: .zero, duration: asset.duration)
      let part = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600), end: CMTime(seconds: to, preferredTimescale: 600)).intersection(whole)
      let made = AVMutableComposition()
      guard !part.isEmpty, let picture = asset.tracks(withMediaType: .video).first,
            let track = made.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { return done(nil) }
      do {
        try track.insertTimeRange(part, of: picture, at: .zero)
        track.preferredTransform = picture.preferredTransform   // (filmed upright: it stays upright)
        if !mute, let sound = asset.tracks(withMediaType: .audio).first,
           let voice = made.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
          // (the sound may start later or stop earlier than the picture)
          let heard = part.intersection(sound.timeRange)
          if !heard.isEmpty { try voice.insertTimeRange(heard, of: sound, at: heard.start - part.start) }
        }
      } catch {
        return done(nil)
      }
      write(made, AVAssetExportPresetPassthrough) { out in
        if out != nil { return done(out) }
        write(made, AVAssetExportPresetHighestQuality, done)   // (a kind of video that can't just be copied)
      }
    }
  }

  private static func write(_ asset: AVAsset, _ preset: String, _ done: @escaping (URL?) -> Void) {
    guard let export = AVAssetExportSession(asset: asset, presetName: preset) else { return done(nil) }
    let out = FileManager.default.temporaryDirectory.appendingPathComponent("cut-\(UUID().uuidString).mov")
    export.outputURL = out
    export.outputFileType = .mov
    export.exportAsynchronously {
      if export.status == .completed { return done(out) }
      try? FileManager.default.removeItem(at: out)
      done(nil)
    }
  }
}
