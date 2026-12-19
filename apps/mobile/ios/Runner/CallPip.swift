import AVKit
import UIKit
import WebRTC
import flutter_webrtc

/// A video call in the small window over other apps (picture in picture), iPhone's way: the other phone's picture,
/// taken straight from WebRTC (flutter_webrtc's track), is drawn here in the system's video-call window, which opens
/// by itself when I leave the app during the call. Asked from lib/services/call_screen.dart (`pip`).
@available(iOS 15.0, *)
final class CallPip: NSObject, AVPictureInPictureControllerDelegate {
  private let content = PipContent()
  private var controller: AVPictureInPictureController?
  private var track: RTCVideoTrack?
  private var trackId: String?
  private lazy var renderer = PipRenderer(layer: content.picture)

  func set(on: Bool, trackId: String?, source: UIView?) {
    guard on, let source, AVPictureInPictureController.isPictureInPictureSupported() else { return stop() }
    if controller == nil {
      let from = AVPictureInPictureController.ContentSource(activeVideoCallSourceView: source, contentViewController: content)
      let c = AVPictureInPictureController(contentSource: from)
      c.canStartPictureInPictureAutomaticallyFromInline = true
      c.delegate = self
      controller = c
    }
    if trackId != self.trackId { watch(trackId) }
  }

  private func watch(_ id: String?) {
    track?.remove(renderer)
    track = nil
    trackId = id
    guard let id, let t = FlutterWebRTCPlugin.sharedSingleton()?.remoteTrack(forId: id) as? RTCVideoTrack else { return }
    t.add(renderer)
    track = t
  }

  func stop() {
    controller?.stopPictureInPicture()
    controller = nil
    watch(nil)
    content.picture.flushAndRemoveImage()
  }
}

/// The small window's page: the picture, filling it.
@available(iOS 15.0, *)
final class PipContent: AVPictureInPictureVideoCallViewController {
  let picture = AVSampleBufferDisplayLayer()

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    picture.videoGravity = .resizeAspectFill
    view.layer.addSublayer(picture)
    preferredContentSize = CGSize(width: 9, height: 16)
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    picture.frame = view.bounds
  }
}

/// Each WebRTC frame of their picture into the window's layer (a camera's frame as it is; a software-decoded one,
/// I420, copied into a pixel buffer first), turned the way WebRTC says.
final class PipRenderer: NSObject, RTCVideoRenderer {
  private let layer: AVSampleBufferDisplayLayer
  private var pool: CVPixelBufferPool?
  private var poolSize = CGSize.zero
  private var turn: RTCVideoRotation = ._0

  init(layer: AVSampleBufferDisplayLayer) {
    self.layer = layer
  }

  func setSize(_ size: CGSize) {}

  func renderFrame(_ frame: RTCVideoFrame?) {
    guard let frame, let pixels = pixelBuffer(frame.buffer) else { return }
    var format: CMVideoFormatDescription?
    CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: pixels, formatDescriptionOut: &format)
    guard let format else { return }
    var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid)
    var sample: CMSampleBuffer?
    CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: pixels, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sample)
    guard let sample else { return }
    if let marks = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true), CFArrayGetCount(marks) > 0 {
      let mark = unsafeBitCast(CFArrayGetValueAtIndex(marks, 0), to: CFMutableDictionary.self)
      CFDictionarySetValue(mark, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(), Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
    }
    let rotation = frame.rotation
    DispatchQueue.main.async { [layer] in
      if rotation != self.turn {
        self.turn = rotation
        let angle: CGFloat = switch rotation {
        case ._90: .pi / 2
        case ._180: .pi
        case ._270: -.pi / 2
        default: 0
        }
        layer.setAffineTransform(CGAffineTransform(rotationAngle: angle))
      }
      if layer.status == .failed { layer.flush() }
      layer.enqueue(sample)
    }
  }

  private func pixelBuffer(_ buffer: RTCVideoFrameBuffer) -> CVPixelBuffer? {
    if let b = buffer as? RTCCVPixelBuffer { return b.pixelBuffer }
    let i420 = buffer.toI420()
    let w = Int(i420.width), h = Int(i420.height)
    if pool == nil || poolSize != CGSize(width: w, height: h) {
      let attrs: [CFString: Any] = [
        kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        kCVPixelBufferWidthKey: w, kCVPixelBufferHeightKey: h,
        kCVPixelBufferIOSurfacePropertiesKey: [:] as [CFString: Any],
      ]
      CVPixelBufferPoolCreate(nil, nil, attrs as CFDictionary, &pool)
      poolSize = CGSize(width: w, height: h)
    }
    guard let pool else { return nil }
    var out: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &out)
    guard let out else { return nil }
    CVPixelBufferLockBaseAddress(out, [])
    defer { CVPixelBufferUnlockBaseAddress(out, []) }
    // Y as it is; U and V side by side (NV12)
    if let y = CVPixelBufferGetBaseAddressOfPlane(out, 0) {
      let stride = CVPixelBufferGetBytesPerRowOfPlane(out, 0)
      for row in 0..<h {
        memcpy(y + row * stride, i420.dataY + row * Int(i420.strideY), w)
      }
    }
    if let uv = CVPixelBufferGetBaseAddressOfPlane(out, 1)?.assumingMemoryBound(to: UInt8.self) {
      let stride = CVPixelBufferGetBytesPerRowOfPlane(out, 1)
      let cw = Int(i420.chromaWidth), ch = Int(i420.chromaHeight)
      for row in 0..<ch {
        let u = i420.dataU + row * Int(i420.strideU), v = i420.dataV + row * Int(i420.strideV)
        let line = uv + row * stride
        for col in 0..<cw {
          line[col * 2] = u[col]
          line[col * 2 + 1] = v[col]
        }
      }
    }
    return out
  }
}
