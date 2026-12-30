import Flutter
import ImageIO
import UIKit

/// What other apps share to TalkBie on an iPhone (lib/services/share_service.dart). The share extension leaves it in the folder
/// the two have in common (TalkBieShare/ShareViewController.swift); the app takes it when it opens or comes back.
final class Shares {
  static let shared = Shares()

  private static let group = "group.com.talkbie.app"
  private static let side = 2048
  private static let keep: TimeInterval = 24 * 3600

  private var dart: FlutterMethodChannel?
  private let work = DispatchQueue(label: "com.talkbie.app.shares", qos: .userInitiated)
  /// taken by the page and not done with
  private var taken: String?

  private var root: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Shares.group)?.appendingPathComponent("share", isDirectory: true)
  }

  func arrived() { dart?.invokeMethod("shared", arguments: nil) }

  func listen(_ messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "talkbie/share", binaryMessenger: messenger)
    dart = ch
    ch.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      let a = call.arguments as? [String: Any]
      let id = (a?["id"] as? String).flatMap { UUID(uuidString: $0) == nil ? nil : $0 }
      switch call.method {
      case "take":
        result(self.take())
      case "files":
        guard let id, let root = self.root else { return result([]) }
        self.work.async {
          let list = Shares.files(root.appendingPathComponent(id, isDirectory: true))
          DispatchQueue.main.async { result(list) }
        }
      case "done":
        if self.taken == id { self.taken = nil }
        if let id, let root = self.root {
          self.work.async { try? FileManager.default.removeItem(at: root.appendingPathComponent(id, isDirectory: true)) }
        }
        result(nil)
      case "words":   // the extension's texts, in the app's language
        UserDefaults(suiteName: Shares.group)?.set((a ?? [:]).compactMapValues { $0 as? String }, forKey: "shareWords")
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func note(_ dir: URL) -> [String: Any]? {
    guard let d = try? Data(contentsOf: dir.appendingPathComponent("share.json")) else { return nil }
    return try? JSONSerialization.jsonObject(with: d) as? [String: Any]
  }

  /// the newest one; the older ones go (a folder without its note is still being written: left, unless it is old)
  private func take() -> [String: Any]? {
    guard let root, let dirs = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.creationDateKey]) else { return nil }
    let now = Date()
    var best: (id: String, at: Double, note: [String: Any])?
    var old: [URL] = []
    for d in dirs where d.lastPathComponent != taken {
      let made = (try? d.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? now
      if now.timeIntervalSince(made) > Shares.keep { old.append(d); continue }
      guard let n = Shares.note(d) else { continue }
      let at = n["at"] as? Double ?? 0
      if let b = best {
        if at <= b.at { old.append(d); continue }
        old.append(root.appendingPathComponent(b.id, isDirectory: true))
      }
      best = (d.lastPathComponent, at, n)
    }
    work.async { old.forEach { try? FileManager.default.removeItem(at: $0) } }
    guard let best else { return nil }
    taken = best.id
    return ["id": best.id, "text": best.note["text"] as? String ?? "", "files": (best.note["files"] as? [Any])?.count ?? 0]
  }

  private static func files(_ dir: URL) -> [[String: String]] {
    (note(dir)?["files"] as? [[String: String]] ?? []).map { f in
      guard let file = f["file"], !file.contains("/") else { return [:] }   // (it couldn't be read: the page says so)
      let from = dir.appendingPathComponent(file)
      guard f["kind"] == "photo" else { return ["path": from.path, "name": f["name"] ?? file, "kind": f["kind"] ?? "doc"] }
      let out = dir.appendingPathComponent("photo-\(file).jpg")
      guard let jpg = autoreleasepool(invoking: { photo(from) }), (try? jpg.write(to: out)) != nil else { return [:] }
      return ["path": out.path, "name": "photo.jpg", "kind": "photo"]
    }
  }

  /// The photo, upright and at most 2048 px, as a JPEG; drawn again, so where it was taken doesn't go with it.
  private static func photo(_ file: URL) -> Data? {
    let small: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: side,
    ]
    guard let src = CGImageSourceCreateWithURL(file as CFURL, nil),
      let img = CGImageSourceCreateThumbnailAtIndex(src, 0, small as CFDictionary)
    else { return nil }
    let size = CGSize(width: img.width, height: img.height)
    let f = UIGraphicsImageRendererFormat()
    f.scale = 1
    f.opaque = true
    return UIGraphicsImageRenderer(size: size, format: f).jpegData(withCompressionQuality: 0.85) { c in
      UIColor.white.setFill()   // (behind see-through parts)
      c.fill(CGRect(origin: .zero, size: size))
      UIImage(cgImage: img).draw(in: CGRect(origin: .zero, size: size))
    }
  }
}
