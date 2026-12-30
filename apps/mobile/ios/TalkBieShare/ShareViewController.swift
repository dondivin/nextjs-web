import UIKit
import UniformTypeIdentifiers

/// TalkBie in the iPhone's share sheet. It sends nothing itself (the encryption keys are the app's alone): it copies what was
/// shared into the folder it has in common with the app, opens the app, and closes. The app asks which chats (Shares.swift).
/// Each share is one folder: share/<id>/ with the files and share.json { at, text, files: [{ file, name, kind }] }, written last.
final class ShareViewController: UIViewController {
  private static let group = "group.com.talkbie.app"
  private static let most = 10

  private let words = UserDefaults(suiteName: group)?.dictionary(forKey: "shareWords") as? [String: String] ?? [:]
  private let label = UILabel()
  private let button = UIButton(type: .system)
  private var started = false

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    label.font = .preferredFont(forTextStyle: .body)
    label.adjustsFontForContentSizeCategory = true
    label.textAlignment = .center
    label.numberOfLines = 0
    label.text = words["reading"] ?? "Getting it ready"   // (English only until the app has been opened once)
    button.setTitle(words["close"] ?? "Close", for: .normal)
    button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    button.addTarget(self, action: #selector(close), for: .touchUpInside)
    button.isHidden = true
    let stack = UIStackView(arrangedSubviews: [label, button])
    stack.axis = .vertical
    stack.spacing = 20
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
      stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
      button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !started else { return }
    started = true
    Task { @MainActor in
      guard await keep() else { return say(words["failed"] ?? "This couldn't be shared.") }
      openApp()
    }
  }

  @objc private func close() { extensionContext?.completeRequest(returningItems: nil) }

  private func say(_ s: String) {
    label.text = s
    button.isHidden = false
    UIAccessibility.post(notification: .screenChanged, argument: label)
  }

  /// There is no official way to open one's app from here; this is the one other chat apps use. When iOS refuses, the page
  /// says to open TalkBie: what was shared waits there.
  private func openApp() {
    let url = URL(string: "talkbie://share")!
    var next: UIResponder? = self
    while let r = next {
      if let app = r as? UIApplication {
        app.open(url, options: [:]) { [weak self] ok in
          guard let self else { return }
          if ok { self.close() } else { self.say(self.words["open"] ?? "Open TalkBie to send it.") }
        }
        return
      }
      next = r.next
    }
    say(words["open"] ?? "Open TalkBie to send it.")
  }

  // ---- what was shared -------------------------------------------------------

  private func keep() async -> Bool {
    guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.group) else { return false }
    let dir = root.appendingPathComponent("share/\(UUID().uuidString.lowercased())", isDirectory: true)
    let all = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
    var texts: [String] = []
    var files: [[String: String]] = []
    do {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      for p in all {
        // (a file is also "a link": looked at first)
        if let kind = Self.kind(p) {
          guard files.count < Self.most else { continue }
          files.append(await file(p, kind, to: dir, at: files.count) ?? ["kind": kind])   // (without `file`: it can't be read)
        } else if p.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
          if let u = await item(p, .url) as? URL { texts.append(u.absoluteString) }
        } else if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
          let t = await item(p, .plainText)
          if let s = t as? String ?? (t as? Data).flatMap({ String(data: $0, encoding: .utf8) }) { texts.append(s) }
        }
      }
      // (some apps give the link twice: inside the words and by itself)
      let once = texts.enumerated().filter { i, t in !texts.enumerated().contains { j, o in i != j && o.contains(t) && (o != t || j < i) } }
      let text = String(once.map(\.element).joined(separator: "\n").prefix(10_000))
      guard !text.isEmpty || !files.isEmpty else {
        try? FileManager.default.removeItem(at: dir)
        return false
      }
      let note: [String: Any] = ["at": Date().timeIntervalSince1970, "text": text, "files": files]
      try JSONSerialization.data(withJSONObject: note).write(to: dir.appendingPathComponent("share.json"), options: .atomic)
      return true
    } catch {
      try? FileManager.default.removeItem(at: dir)
      return false
    }
  }

  private static func kind(_ p: NSItemProvider) -> String? {
    if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) { return "photo" }
    if p.hasItemConformingToTypeIdentifier(UTType.movie.identifier) { return "video" }
    if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) { return "doc" }
    // a document given as its bytes: neither words nor a link
    let plain = [UTType.url, .plainText].contains { p.hasItemConformingToTypeIdentifier($0.identifier) }
    return !plain && p.hasItemConformingToTypeIdentifier(UTType.data.identifier) ? "doc" : nil
  }

  private func file(_ p: NSItemProvider, _ kind: String, to dir: URL, at i: Int) async -> [String: String]? {
    let wanted: UTType = kind == "photo" ? .image : kind == "video" ? .movie : .data
    // the type it really has (public.jpeg, com.adobe.pdf …): iOS then hands over the file itself, never held in memory
    let type = p.registeredTypeIdentifiers.first { $0 != UTType.fileURL.identifier && UTType($0)?.conforms(to: wanted) == true }
    if let type {
      let name = p.suggestedName
      let got: [String: String]? = await withCheckedContinuation { c in
        p.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
          c.resume(returning: url.flatMap { Self.copy($0, name: name, type: type, kind, to: dir, at: i) })
        }
      }
      if let got { return got }
    }
    // the others: a link to the file, a picture in memory (a screenshot), or its bytes
    let any = await item(p, p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) ? .fileURL : wanted)
    if let u = any as? URL, u.isFileURL { return Self.copy(u, name: nil, type: nil, kind, to: dir, at: i) }
    guard kind == "photo", let d = (any as? UIImage)?.jpegData(compressionQuality: 0.9) ?? any as? Data else { return nil }
    let out = dir.appendingPathComponent("\(i)")
    return (try? d.write(to: out)) == nil ? nil : ["file": "\(i)", "name": "photo.jpg", "kind": kind]
  }

  private static func copy(_ from: URL, name: String?, type: String?, _ kind: String, to dir: URL, at i: Int) -> [String: String]? {
    let mine = from.startAccessingSecurityScopedResource()
    defer { if mine { from.stopAccessingSecurityScopedResource() } }
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: from.path, isDirectory: &isDir), !isDir.boolValue else { return nil }   // (a folder)
    var called = name ?? from.lastPathComponent
    if (called as NSString).pathExtension.isEmpty {
      let ext = from.pathExtension.isEmpty ? type.flatMap { UTType($0)?.preferredFilenameExtension } ?? "" : from.pathExtension
      if !ext.isEmpty { called += ".\(ext)" }
    }
    called = called.components(separatedBy: CharacterSet(charactersIn: "/\\:").union(.controlCharacters)).joined(separator: "_")
    // (kept under a number with its ending: two may have the same name)
    let ext = (called as NSString).pathExtension.filter { $0.isLetter || $0.isNumber }
    let kept = ext.isEmpty ? "\(i)" : "\(i).\(ext)"
    guard (try? FileManager.default.copyItem(at: from, to: dir.appendingPathComponent(kept))) != nil else { return nil }
    return ["file": kept, "name": String(called.suffix(120)), "kind": kind]
  }

  private func item(_ p: NSItemProvider, _ type: UTType) async -> NSSecureCoding? {
    await withCheckedContinuation { c in
      p.loadItem(forTypeIdentifier: type.identifier, options: nil) { v, _ in c.resume(returning: v) }
    }
  }
}
