import Flutter
import ImageIO
import UIKit

/// Pictures as JPEG, smaller when asked (lib/services/oc_pictures.dart).
final class Pictures {
  static let shared = Pictures()
  private let work = DispatchQueue(label: "com.talkbie.app.pictures", qos: .userInitiated)

  func listen(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "talkbie/pictures", binaryMessenger: messenger).setMethodCallHandler { [work] call, result in
      guard call.method == "jpeg" else { return result(FlutterMethodNotImplemented) }
      let a = call.arguments as? [String: Any]
      guard let bytes = (a?["bytes"] as? FlutterStandardTypedData)?.data else { return result(nil) }
      let side = min(max(a?["side"] as? Int ?? 2048, 16), 4096), quality = min(max(a?["quality"] as? Int ?? 85, 1), 100)
      work.async {
        let out = autoreleasepool { Pictures.jpeg(bytes, side: side, quality: CGFloat(quality) / 100) }
        DispatchQueue.main.async { result(out.map { FlutterStandardTypedData(bytes: $0) }) }
      }
    }
  }

  static func jpeg(_ data: Data, side: Int, quality: CGFloat) -> Data? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
          // (read at the size wanted, upright)
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
          ] as CFDictionary) else { return nil }
    let see = image.alphaInfo
    if see == .none || see == .noneSkipFirst || see == .noneSkipLast { return UIImage(cgImage: image).jpegData(compressionQuality: quality) }
    // (JPEG has no see-through: white behind it, not black)
    let size = CGSize(width: image.width, height: image.height), format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: quality) { c in
      UIColor.white.setFill()
      c.fill(CGRect(origin: .zero, size: size))
      UIImage(cgImage: image).draw(in: CGRect(origin: .zero, size: size))
    }
  }
}
