import Flutter
import PushKit
import UIKit
import UserNotifications
import flutter_callkit_incoming

/// Calls ring on iPhones through CallKit, even when the app is closed: the server sends a VoIP push (PushKit) to this
/// phone's VoIP token, and this code shows the system call screen at once (Apple requires it for every VoIP push).
/// Answer / Decline / End on that screen reach the Dart side (PushService → CallService).
@main
@objc class AppDelegate: FlutterAppDelegate, PKPushRegistryDelegate {
  private var voipRegistry: PKPushRegistry?
  private var callScreen: FlutterMethodChannel?
  /// the small window of a video call (CallPip.swift), iOS 15+
  private var pipBox: AnyObject?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let r = registrar(forPlugin: "TalkBieCallScreen") {
      callScreen = AppDelegate.callScreen(r.messenger()) { [weak self] on, track in self?.pip(on: on, track: track) }
      listenForShareStop()
    }
    if let r = registrar(forPlugin: "TalkBieNotices") { Notices.shared.listen(r.messenger()) }
    if let r = registrar(forPlugin: "TalkBiePlaces") { Places.shared.listen(r.messenger()) }
    if let r = registrar(forPlugin: "TalkBieTranslate") { Translate.shared.listen(r.messenger()) }
    if let r = registrar(forPlugin: "TalkBiePictures") { Pictures.shared.listen(r.messenger()) }
    if let r = registrar(forPlugin: "TalkBieNoBackup") { NoBackup.listen(r.messenger()) }
    if let r = registrar(forPlugin: "TalkBieVideos") { Videos.shared.listen(r.messenger()) }
    if let r = registrar(forPlugin: "TalkBieVoiceText") { VoiceText.shared.listen(r.messenger()) }
    if let r = registrar(forPlugin: "TalkBieShares") { Shares.shared.listen(r.messenger()) }
    UNUserNotificationCenter.current().delegate = self   // (before the app has started: a reply or a tap may be why it starts)
    let registry = PKPushRegistry(queue: DispatchQueue.main)
    registry.delegate = self
    registry.desiredPushTypes = [.voIP]
    voipRegistry = registry
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Apple's address of this phone, for messages (Notices.swift hands it to Dart)
  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Foundation.Data) {
    Notices.shared.gotToken(deviceToken)
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    NSLog("push: Apple gave no token: %@", error.localizedDescription)
    Notices.shared.gotToken(nil)
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }

  // talkbie://share: the share extension left something (Shares.swift)
  override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    if url.scheme == "talkbie" {
      Shares.shared.arrived()
      return true
    }
    return super.application(app, open: url, options: options)
  }

  // a message while the app is open: the app shows it itself
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if Notices.isMessage(notification) { return completionHandler([]) }
    super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
  }

  // a message notification tapped or answered (Notices.swift); the others go to the plugins
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if Notices.shared.took(response, done: completionHandler) { return }
    super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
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

  /// The screen during a call (lib/services/call_screen.dart): `near` turns the ear sensor on (dark at the ear, lit
  /// again away from it or when it is turned off), `awake` keeps it from dimming (a video call).
  @discardableResult
  static func callScreen(_ messenger: FlutterBinaryMessenger, pip: @escaping (Bool, String?) -> Void) -> FlutterMethodChannel {
    let channel = FlutterMethodChannel(name: "talkbie/call_screen", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      if call.method == "pip", let a = call.arguments as? [String: Any] {
        pip((a["on"] as? Bool) == true, a["track"] as? String)
        return result(nil)
      }
      guard call.method == "set", let a = call.arguments as? [String: Any] else { return result(FlutterMethodNotImplemented) }
      UIDevice.current.isProximityMonitoringEnabled = (a["near"] as? Bool) == true
      UIApplication.shared.isIdleTimerDisabled = (a["awake"] as? Bool) == true
      result(nil)
    }
    return channel
  }

  /// A video call under way: leaving the app keeps their picture in a small window (iOS 15+).
  private func pip(on: Bool, track: String?) {
    guard #available(iOS 15.0, *) else { return }
    let p = (pipBox as? CallPip) ?? CallPip()
    pipBox = p
    p.set(on: on, trackId: track, source: window?.rootViewController?.view)
  }

  /// The TalkBie Screen extension says when the phone's own Stop (the red bar, Control Centre) ended the sharing:
  /// passed to Dart as `shareStopped`, so the call goes back to the camera.
  private func listenForShareStop() {
    let me = Unmanaged.passUnretained(self).toOpaque()
    CFNotificationCenterAddObserver(
      CFNotificationCenterGetDarwinNotifyCenter(), me,
      { _, observer, _, _, _ in
        guard let observer else { return }
        let app = Unmanaged<AppDelegate>.fromOpaque(observer).takeUnretainedValue()
        DispatchQueue.main.async { app.callScreen?.invokeMethod("shareStopped", arguments: nil) }
      },
      "com.talkbie.app.screen.stopped" as CFString, nil, .deliverImmediately)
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
