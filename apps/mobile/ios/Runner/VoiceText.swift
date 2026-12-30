import Flutter
import Speech

/// Joins what the recogniser says while it listens. Newer iPhones start over after every pause (the text so far is no
/// longer in the next result); older ones repeat everything each time. Either way nothing is lost or said twice.
struct HeardText {
  private(set) var done: [String] = []
  private var now = ""

  /// [ends]: this part is finished (a pause, or the end)
  mutating func hear(_ text: String, ends: Bool) {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if !t.isEmpty {
      let all = done.joined(separator: " ")
      // (the whole text again: it takes the place of the parts)
      if !done.isEmpty, HeardText.plain(t).hasPrefix(HeardText.plain(all)) { done = [] }
      now = t
    }
    if ends && !now.isEmpty {
      if done.last.map(HeardText.plain) != HeardText.plain(now) || t.isEmpty { done.append(now) }
      now = ""
    }
  }

  var text: String { (done + [now]).filter { !$0.isEmpty }.joined(separator: " ") }

  /// letters and digits only: the last result adds capitals and commas to the same words
  private static func plain(_ s: String) -> String { String(s.lowercased().unicodeScalars.filter(CharacterSet.alphanumerics.contains)) }
}

/// A voice message as text, written by this iPhone itself (lib/services/voice_text_service.dart). Only languages it
/// can do alone are offered, and every request says so: the recording never goes to Apple.
final class VoiceText: NSObject {
  static let shared = VoiceText()

  private var task: SFSpeechRecognitionTask?
  private var recogniser: SFSpeechRecognizer?
  /// each reading has a number: a late answer to an older one does nothing
  private var turn = 0
  private var answer: FlutterResult?

  func listen(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "talkbie/voice_text", binaryMessenger: messenger).setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      let a = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "languages": self.languages(a["locale"] as? String ?? "en", result)
      case "permission":
        if self.state != "ask" || a["ask"] as? Bool != true { return result(self.state) }
        SFSpeechRecognizer.requestAuthorization { _ in DispatchQueue.main.async { result(self.state) } }
      case "read": self.read(a["path"] as? String ?? "", a["lang"] as? String ?? "", a["seconds"] as? Double ?? 0, result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private var state: String {
    switch SFSpeechRecognizer.authorizationStatus() {
    case .authorized: return "granted"
    case .notDetermined: return "ask"
    default: return "blocked"
    }
  }

  /// one per language, in this phone's own region when there is one
  private func languages(_ locale: String, _ result: @escaping FlutterResult) {
    // (a recogniser is made for each: not on the main thread)
    DispatchQueue.global(qos: .userInitiated).async {
      let mine = Locale.preferredLanguages.map { $0.replacingOccurrences(of: "_", with: "-") } + ["en-US", "fr-FR", "es-ES", "pt-BR", "de-DE", "it-IT", "zh-CN"]
      let all = SFSpeechRecognizer.supportedLocales().map { $0.identifier.replacingOccurrences(of: "_", with: "-") }.sorted()
      let names = Locale(identifier: locale)
      var seen = Set<String>(), out: [[String: Any]] = []
      for tag in mine.filter(all.contains) + all {
        let code = String(tag.split(separator: "-")[0])
        if seen.contains(code) { continue }
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: tag)), r.supportsOnDeviceRecognition else { continue }
        seen.insert(code)
        out.append(["tag": tag, "name": names.localizedString(forLanguageCode: code) ?? tag, "ready": true])
      }
      DispatchQueue.main.async { result(out) }
    }
  }

  private func read(_ path: String, _ lang: String, _ seconds: Double, _ result: @escaping FlutterResult) {
    finish(nil, error: "failed")   // (one at a time; the app waits its turn)
    guard state == "granted" else { return result(FlutterError(code: "denied", message: nil, details: nil)) }
    guard let r = SFSpeechRecognizer(locale: Locale(identifier: lang)), r.supportsOnDeviceRecognition else {
      return result(FlutterError(code: "language", message: nil, details: nil))
    }
    let ask = SFSpeechURLRecognitionRequest(url: URL(fileURLWithPath: path))
    ask.requiresOnDeviceRecognition = true
    ask.shouldReportPartialResults = true
    ask.taskHint = .dictation
    if #available(iOS 16, *) { ask.addsPunctuation = true }
    turn += 1
    let now = turn
    answer = result
    recogniser = r   // (kept until it is over)
    var heard = HeardText()
    task = r.recognitionTask(with: ask) { said, error in
      DispatchQueue.main.async {
        guard now == self.turn else { return }
        if let s = said { heard.hear(s.bestTranscription.formattedString, ends: s.isFinal || s.speechRecognitionMetadata != nil) }
        if let e = error as NSError? {
          // (stopped after some words: they are kept)
          if !heard.text.isEmpty && e.domain == "kAFAssistantErrorDomain" { return self.finish(heard.text) }
          let code = e.domain == "kLSRErrorDomain" && e.code == 201 ? "off" : e.domain == "kAFAssistantErrorDomain" && e.code == 1110 ? "none" : "failed"
          return self.finish(nil, error: code)
        }
        if said?.isFinal == true { self.finish(heard.text) }
      }
    }
    // (a recogniser that never answers)
    DispatchQueue.main.asyncAfter(deadline: .now() + 30 + seconds * 2) {
      if now == self.turn { self.finish(nil, error: "failed") }
    }
  }

  private func finish(_ text: String?, error: String? = nil) {
    guard let answer else { return }
    self.answer = nil
    turn += 1
    task?.cancel()
    task = nil
    recogniser = nil
    if let error { return answer(FlutterError(code: error, message: nil, details: nil)) }
    answer(text ?? "")
  }
}
