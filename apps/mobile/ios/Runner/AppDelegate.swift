import Flutter
import PushKit
import UIKit
import flutter_callkit_incoming

/// Calls ring on iPhones through CallKit, even when the app is closed: the server sends a VoIP push (PushKit) to this
/// phone's VoIP token, and this code shows the system call screen at once (Apple requires it for every VoIP push).
/// Answer / Decline / End on that screen reach the Dart side (PushService → CallService).
@main
@objc class AppDelegate: FlutterAppDelegate, PKPushRegistryDelegate {
  private var voipRegistry: PKPushRegistry?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let registry = PKPushRegistry(queue: DispatchQueue.main)
    registry.delegate = self
    registry.desiredPushTypes = [.voIP]
    voipRegistry = registry
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // the VoIP token: kept by the plugin; the Dart side sends it to the server (push-subscribe, `voip`)
  func pushRegistry(_ registry: PKPushRegistry, didUpdate credentials: PKPushCredentials, for type: PKPushType) {
    let token = credentials.token.map { String(format: "%02x", $0) }.joined()
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP(token)
  }

  func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP("")
  }

  // a call: { kind: "call", id, from, name, video: "1"|"0", accept, decline, missed } (src/chat/calls.ts, push.ts)
  func pushRegistry(
    _ registry: PKPushRegistry, didReceiveIncomingPushWith payload: PKPushPayload, for type: PKPushType,
    completion: @escaping () -> Void
  ) {
    guard type == .voIP else { return completion() }
    let p = payload.dictionaryPayload
    let callId = p["id"] as? String ?? UUID().uuidString.replacingOccurrences(of: "-", with: "")
    let name = (p["name"] as? String) ?? (p["title"] as? String) ?? ""
    let video = (p["video"] as? String) == "1"
    var info = [String: Any?]()
    info["id"] = AppDelegate.uuidOf(callId)   // the same UUID the Dart side makes (OcRing.uuidOf)
    info["nameCaller"] = name
    info["handle"] = name
    info["appName"] = "TalkBie"
    info["type"] = video ? 1 : 0
    info["duration"] = 45000   // the server gives up after 45 s: missed
    info["extra"] = ["callId": callId, "from": p["from"] as? String ?? "", "name": name, "video": video]
    info["missedCallNotification"] = ["showNotification": true, "isShowCallback": false, "subtitle": p["missed"] as? String ?? ""]
    info["callingNotification"] = ["showNotification": false]
    info["ios"] = [
      "handleType": "generic", "supportsVideo": true, "supportsDTMF": false, "supportsHolding": false,
      "supportsGrouping": false, "supportsUngrouping": false, "maximumCallGroups": 1, "maximumCallsPerCallGroup": 1,
      "includesCallsInRecents": true, "ringtonePath": "system_ringtone_default",
    ]
    let data = flutter_callkit_incoming.Data(args: info)
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.showCallkitIncoming(data, fromPushKit: true) {
      completion()
    }
  }

  /// a call id (24 hex) as a UUID, padded with zeros: the same rule as OcRing.uuidOf in Dart
  static func uuidOf(_ callId: String) -> String {
    var h = callId.lowercased()
    while h.count < 32 { h += "0" }
    let c = Array(h.prefix(32))
    func part(_ a: Int, _ b: Int) -> String { String(c[a..<b]) }
    return "\(part(0, 8))-\(part(8, 12))-\(part(12, 16))-\(part(16, 20))-\(part(20, 32))"
  }
}
