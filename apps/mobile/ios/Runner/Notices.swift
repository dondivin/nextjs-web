import Flutter
import UIKit
import UserNotifications

/// Message notifications on an iPhone (lib/services/notice_service.dart). The system shows them from the server's push;
/// this adds the Reply button (the push asks for it with `category: "message"`, src/chat/push-native.ts), hands a reply
/// or a tap to Dart, and removes a chat's notifications once it is read. A reply opens nothing: iOS starts the app in the
/// background for it when it is closed.
final class Notices {
  static let shared = Notices()

  private static let category = "message"
  private static let replyAction = "reply"

  private var dart: FlutterMethodChannel?
  /// Dart said `begin`: it takes calls
  private var ready = false
  private var waiting: [() -> Void] = []
  private var toOpen: String?
  private var failedWord = ""

  func listen(_ messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "talkbie/notices", binaryMessenger: messenger)
    dart = ch
    ch.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      let a = call.arguments as? [String: Any]
      switch call.method {
      case "begin":
        self.ready = true
        var answer: [String: Any] = ["front": UIApplication.shared.applicationState != .background]
        if let room = self.toOpen { answer["open"] = room }
        self.toOpen = nil
        result(answer)
        let todo = self.waiting
        self.waiting = []
        todo.forEach { $0() }
      case "words":
        self.words(a ?? [:])
        result(nil)
      case "token":
        self.token(result)
      case "clear":
        self.clear(a?["room"] as? String)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// the Reply button in the app's language; iOS keeps it for when the app is closed
  private func words(_ w: [String: Any]) {
    failedWord = w["failed"] as? String ?? ""
    let reply = UNTextInputNotificationAction(
      identifier: Notices.replyAction, title: w["reply"] as? String ?? "",
      options: [.authenticationRequired],   // on a locked phone, only its owner writes in my name
      textInputButtonTitle: w["send"] as? String ?? "", textInputPlaceholder: w["hint"] as? String ?? "")
    let mine = UNNotificationCategory(identifier: Notices.category, actions: [reply], intentIdentifiers: [], options: [])
    let center = UNUserNotificationCenter.current()
    // (the calls' plugin has its own: kept)
    center.getNotificationCategories { all in
      center.setNotificationCategories(Set(all.filter { $0.identifier != Notices.category }).union([mine]))
    }
  }

  // ---- Apple's address of this phone (the server sends to it; no Firebase on iPhones) ----
  private var asking: [(String?) -> Void] = []

  /// Asks once whether notifications may show, then Apple for the token. Calls ring without that permission (CallKit),
  /// so the token is asked for whatever the answer is.
  private func token(_ result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] _, _ in
      DispatchQueue.main.async {
        guard let self else { return result(nil) }
        var answered = false
        let answer: (String?) -> Void = { hex in
          if !answered { result(hex) }
          answered = true
        }
        self.asking.append(answer)
        UIApplication.shared.registerForRemoteNotifications()
        // (without a network Apple says nothing at all: the app asks again at its next start)
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { answer(nil) }
      }
    }
  }

  /// from AppDelegate: Apple's answer (nil: refused)
  func gotToken(_ token: Data?) {
    let hex = token?.map { String(format: "%02x", $0) }.joined()
    let waiting = asking
    asking = []
    waiting.forEach { $0(hex) }
  }

  /// one chat's notifications go (nil: every chat's)
  private func clear(_ room: String?) {
    let center = UNUserNotificationCenter.current()
    center.getDeliveredNotifications { list in
      let ids = list.filter { Notices.isMessage($0) && (room == nil || $0.request.content.userInfo["room"] as? String == room) }.map { $0.request.identifier }
      if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
    }
  }

  /// a message, an invitation, a chat request: the app shows them itself when it is open, and they go when they are read
  static func isMessage(_ n: UNNotification) -> Bool { ["msg", "invite", "request"].contains(n.request.content.userInfo["kind"] as? String ?? "") }

  /// A message notification was tapped, or answered. False: not one of ours.
  func took(_ response: UNNotificationResponse, done: @escaping () -> Void) -> Bool {
    let content = response.notification.request.content
    // (an invitation from someone I don't chat with, a chat request, a missed call: a tap opens their chat, or the requests)
    let kind = content.userInfo["kind"] as? String ?? ""
    guard ["msg", "invite", "request", "missedCall"].contains(kind), let room = content.userInfo["room"] as? String else { return false }
    if let r = response as? UNTextInputNotificationResponse, r.actionIdentifier == Notices.replyAction {
      reply(r.userText, room: room, to: content, done: done)
      return true
    }
    if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
      if ready { dart?.invokeMethod("open", arguments: ["room": room]) } else { toOpen = room }
    }
    done()
    return true
  }

  private func reply(_ text: String, room: String, to content: UNNotificationContent, done: @escaping () -> Void) {
    // iOS gives about 30 s for this
    var task = UIBackgroundTaskIdentifier.invalid
    var answered = false
    let answer: (Bool, String?) -> Void = { [weak self] ok, why in
      if answered { return }
      answered = true
      let end = {
        done()
        if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
        task = .invalid
      }
      if ok { end() } else { self?.failed(text, why, content, then: end) }
    }
    task = UIApplication.shared.beginBackgroundTask { answer(false, nil) }
    DispatchQueue.main.asyncAfter(deadline: .now() + 26) { answer(false, nil) }
    let ask = { [weak self] in
      guard let dart = self?.dart else { return answer(false, nil) }
      let a: [String: Any] = ["room": room, "text": text, "id": content.userInfo["id"] as? String ?? "", "key": UUID().uuidString.lowercased()]
      dart.invokeMethod("reply", arguments: a) { r in
        let m = r as? [String: Any]
        answer(m?["ok"] as? Bool == true, m?["why"] as? String)
      }
    }
    if ready { ask() } else { waiting.append(ask) }
  }

  /// Not sent: a notification says so and shows what I wrote. It can be answered again; a tap opens the chat.
  private func failed(_ text: String, _ why: String?, _ content: UNNotificationContent, then: @escaping () -> Void) {
    let c = UNMutableNotificationContent()
    c.title = content.title
    let head = [failedWord, why ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    c.body = [head, text].filter { !$0.isEmpty }.joined(separator: "\n")
    c.userInfo = content.userInfo
    c.threadIdentifier = content.threadIdentifier
    c.categoryIdentifier = content.categoryIdentifier
    c.sound = .default
    let room = content.userInfo["room"] as? String ?? ""
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "notsent-" + room, content: c, trigger: nil)) { _ in DispatchQueue.main.async(execute: then) }
  }
}
