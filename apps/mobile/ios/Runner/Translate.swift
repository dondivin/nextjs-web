import Flutter
import NaturalLanguage
import SwiftUI
import Translation

/// A message in another language, translated by this iPhone itself (lib/services/translate_service.dart; iOS 18 and newer,
/// Apple's Translation framework): the message never leaves it. Apple asks the person itself before it downloads a language.
final class Translate: NSObject {
  static let shared = Translate()

  func listen(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "talkbie/translate", binaryMessenger: messenger).setMethodCallHandler { call, result in
      let a = call.arguments as? [String: Any] ?? [:]
      let names = Locale(identifier: a["locale"] as? String ?? "en")
      guard #available(iOS 18.0, *) else {
        return call.method == "languages" ? result([Any]()) : result(FlutterError(code: "failed", message: nil, details: nil))
      }
      switch call.method {
      case "languages":
        Task { @MainActor in result(await Translate.languages(names)) }
      case "translate":
        Task { @MainActor in
          do {
            result(try await Translate.translate(a["text"] as? String ?? "", from: a["from"] as? String, to: a["to"] as? String ?? "", names))
          } catch let p as Problem {
            result(FlutterError(code: p.code, message: nil, details: p.lang))
          } catch {
            result(FlutterError(code: "failed", message: nil, details: nil))
          }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  struct Problem: Error {
    let code: String
    var lang: String?
  }

  /// "fr", "zh-TW"; regions of one language are one ("en-GB" is English)
  @available(iOS 16.0, *)
  static func code(_ l: Locale.Language) -> String {
    let base = l.languageCode?.identifier ?? ""
    return base == "zh" && (l.script?.identifier == "Hant" || l.region?.identifier == "TW") ? "zh-TW" : base
  }

  static func name(_ code: String, _ names: Locale) -> String {
    names.localizedString(forIdentifier: code == "zh-TW" ? "zh-Hant" : code) ?? code
  }

  @available(iOS 18.0, *)
  private static func languages(_ names: Locale) async -> [[String: Any]] {
    var seen = Set<String>()
    return await LanguageAvailability().supportedLanguages.map(code).filter { !$0.isEmpty && seen.insert($0).inserted }.map { ["code": $0, "name": name($0, names)] }
  }

  /// The language of a message, or nil when it isn't sure: short words ("ok", "haha") look like anything.
  static func guess(_ text: String) -> String? {
    let r = NLLanguageRecognizer()
    r.processString(text)
    guard let best = r.languageHypotheses(withMaximum: 1).first, best.value >= 0.6 else { return nil }
    switch best.key {
    case .simplifiedChinese: return "zh"
    case .traditionalChinese: return "zh-TW"
    default: return best.key.rawValue
    }
  }

  @available(iOS 18.0, *)
  @MainActor
  private static func translate(_ text: String, from: String?, to: String, _ names: Locale) async throws -> [String: Any] {
    guard let from = from ?? guess(text) else { throw Problem(code: "unknown") }
    if from.prefix(2) == to.prefix(2) && from == to { throw Problem(code: "same", lang: name(from, names)) }
    let a = Locale.Language(identifier: from == "zh-TW" ? "zh-Hant" : from), b = Locale.Language(identifier: to == "zh-TW" ? "zh-Hant" : to)
    if await LanguageAvailability().status(from: a, to: b) == .unsupported { throw Problem(code: "cant", lang: name(from, names)) }
    let said = try await Asked(text, from: a, to: b).answer()
    return ["text": said, "from": from, "name": name(from, names)]
  }
}

/// One question to Apple's translator. It only answers a view on screen (and asks there before it downloads a language): an
/// empty, invisible one is added for it and taken away after.
@available(iOS 18.0, *)
@MainActor
private final class Asked {
  private let text: String, config: TranslationSession.Configuration
  private var host: UIViewController?
  private var wait: CheckedContinuation<String, Error>?
  private var heard = false

  init(_ text: String, from: Locale.Language, to: Locale.Language) {
    self.text = text
    config = TranslationSession.Configuration(source: from, target: to)
  }

  func answer() async throws -> String {
    guard let top = Asked.top() else { throw Translate.Problem(code: "failed") }
    return try await withCheckedThrowingContinuation { c in
      wait = c
      let view = UIHostingController(rootView: Empty(config: config) { [self] session in await self.ask(session) })
      view.view.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
      view.view.backgroundColor = .clear
      view.view.isUserInteractionEnabled = false
      view.view.accessibilityElementsHidden = true
      host = view
      top.addChild(view)
      top.view.addSubview(view.view)
      view.didMove(toParent: top)
      // (a translator that never comes; once it is there, it may be downloading)
      DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [self] in if !heard { end(.failure(Translate.Problem(code: "failed"))) } }
      DispatchQueue.main.asyncAfter(deadline: .now() + 300) { [self] in end(.failure(Translate.Problem(code: "failed"))) }
    }
  }

  private func ask(_ session: TranslationSession) async {
    heard = true
    do {
      let r = try await session.translate(text)
      end(.success(r.targetText))
    } catch let e as CocoaError where e.code == .userCancelled {
      end(.failure(Translate.Problem(code: "cancelled")))   // (no to the download)
    } catch is CancellationError {
      end(.failure(Translate.Problem(code: "cancelled")))
    } catch {
      end(.failure(Translate.Problem(code: "failed")))
    }
  }

  private func end(_ r: Result<String, Error>) {
    guard let c = wait else { return }
    wait = nil
    host?.willMove(toParent: nil)
    host?.view.removeFromSuperview()
    host?.removeFromParent()
    host = nil
    c.resume(with: r)
  }

  private static func top() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var v = (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.windows.first { $0.isKeyWindow }?.rootViewController
    while let next = v?.presentedViewController, !next.isBeingDismissed { v = next }
    return v
  }

  private struct Empty: View {
    let config: TranslationSession.Configuration
    let ask: (TranslationSession) async -> Void
    var body: some View { Color.clear.translationTask(config) { session in await ask(session) } }
  }
}
