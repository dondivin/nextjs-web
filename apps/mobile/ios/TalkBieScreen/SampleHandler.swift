import CoreImage
import ReplayKit

/// TalkBie Screen: shares the phone's screen in a TalkBie call. iPhone records the screen in this small extension (not
/// in the app), so each picture is sent to the app over a local socket in the shared App Group folder, where WebRTC
/// (flutter_webrtc's broadcast capturer) reads it: an HTTP-style message per picture, headers Content-Length,
/// Buffer-Width, Buffer-Height, Buffer-Orientation, body a JPEG. Nothing leaves the phone from here.
class SampleHandler: RPBroadcastSampleHandler {
  static let appGroup = "group.com.talkbie.app"
  /// told to the app when the phone's own Stop ends the sharing (AppDelegate → Dart `shareStopped`)
  static let stoppedNote = "com.talkbie.app.screen.stopped" as CFString

  private var socket: Int32 = -1
  private let queue = DispatchQueue(label: "com.talkbie.app.screen")
  private let images = CIContext(options: [.useSoftwareRenderer: false])
  private var busy = false
  private var last: CFTimeInterval = 0

  /// enough for a phone screen in a call, light on memory (the extension may use only ~50 MB)
  private let fps: Double = 15
  private let scale: CGFloat = 0.5

  override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
    if !connect() {
      finishBroadcastWithError(NSError(domain: "TalkBieScreen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Open the call in TalkBie first."]))
    }
  }

  override func broadcastFinished() {
    close()
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(Self.stoppedNote), nil, nil, true)
  }

  override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
    guard sampleBufferType == .video, socket >= 0, !busy else { return }
    let now = CACurrentMediaTime()
    guard now - last >= 1 / fps, let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    last = now
    busy = true
    let turn = (CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil) as? NSNumber)?.uint32Value
      ?? CGImagePropertyOrientation.up.rawValue
    let image = CIImage(cvPixelBuffer: pixels).transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    queue.async { [weak self] in
      guard let self else { return }
      defer { self.busy = false }
      guard let space = CGColorSpace(name: CGColorSpace.sRGB),
        let jpeg = self.images.jpegRepresentation(
          of: image, colorSpace: space, options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.6])
      else { return }
      let w = Int(image.extent.width.rounded()), h = Int(image.extent.height.rounded())
      let msg = CFHTTPMessageCreateResponse(nil, 200, nil, kCFHTTPVersion1_1).takeRetainedValue()
      CFHTTPMessageSetHeaderFieldValue(msg, "Content-Length" as CFString, String(jpeg.count) as CFString)
      CFHTTPMessageSetHeaderFieldValue(msg, "Buffer-Width" as CFString, String(w) as CFString)
      CFHTTPMessageSetHeaderFieldValue(msg, "Buffer-Height" as CFString, String(h) as CFString)
      CFHTTPMessageSetHeaderFieldValue(msg, "Buffer-Orientation" as CFString, String(turn) as CFString)
      CFHTTPMessageSetBody(msg, jpeg as CFData)
      guard let data = CFHTTPMessageCopySerializedMessage(msg)?.takeRetainedValue() as Data? else { return }
      if !self.write(data) {
        // (the app closed the call: nothing to share with any more)
        self.close()
        self.finishBroadcastWithError(NSError(domain: "TalkBieScreen", code: 2, userInfo: [NSLocalizedDescriptionKey: "The call has ended."]))
      }
    }
  }

  // ---- the socket to the app ----
  private func connect() -> Bool {
    guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup) else { return false }
    let path = folder.appendingPathComponent("rtc_SSFD").path
    let s = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
    guard s >= 0 else { return false }
    var on: Int32 = 1
    setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let max = MemoryLayout.size(ofValue: addr.sun_path)
    guard path.utf8.count < max else {
      Darwin.close(s)
      return false
    }
    withUnsafeMutablePointer(to: &addr.sun_path) {
      $0.withMemoryRebound(to: CChar.self, capacity: max) { strncpy($0, path, max) }
    }
    // (the app opens its side when sharing starts: a few tries while it gets ready)
    for _ in 0..<10 {
      let ok = withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(s, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
      }
      if ok == 0 {
        socket = s
        return true
      }
      usleep(200_000)
    }
    Darwin.close(s)
    return false
  }

  private func write(_ data: Data) -> Bool {
    data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Bool in
      guard let base = raw.baseAddress else { return false }
      var sent = 0
      while sent < data.count {
        let n = Darwin.write(socket, base + sent, data.count - sent)
        if n <= 0 { return false }
        sent += n
      }
      return true
    }
  }

  private func close() {
    if socket >= 0 { Darwin.close(socket) }
    socket = -1
  }
}
