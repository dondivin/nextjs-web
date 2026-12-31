import CoreLocation
import Flutter
import MapKit

/// Where the phone is, once, when the person asks to send it (lib/services/place_service.dart). Never in the background: only
/// "while using the app" is ever asked for.
final class Places: NSObject, CLLocationManagerDelegate {
  static let shared = Places()

  private lazy var manager: CLLocationManager = {
    let m = CLLocationManager()
    m.delegate = self
    m.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    return m
  }()
  private let coder = CLGeocoder()
  /// who waits for the answer to the phone's own question
  private var asking: [FlutterResult] = []
  /// who waits for a place
  private var looking: [FlutterResult] = []
  private var best: CLLocation?
  /// from now on the first answer is good enough
  private var late = false
  /// a new look; the timers of an older one do nothing
  private var turn = 0

  func listen(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "talkbie/place", binaryMessenger: messenger).setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "allowed": result(self.state == "granted")
      case "permission":
        if self.state != "ask" || (call.arguments as? Bool) != true { return result(self.state) }
        self.asking.append(result)
        self.manager.requestWhenInUseAuthorization()
      case "here": self.here(result)
      case "street": self.street(call.arguments as? [String: Any] ?? [:], result)
      case "find": self.find(call.arguments as? [String: Any] ?? [:], result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private var state: String {
    switch manager.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways: return "granted"
    case .notDetermined: return "ask"
    default: return "blocked"
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if state == "ask" { return }   // (said once at the start, before the question is answered)
    let waiting = asking
    asking = []
    waiting.forEach { $0(state) }
  }

  private func here(_ result: @escaping FlutterResult) {
    // (this question may be slow: not on the main thread)
    DispatchQueue.global().async {
      let on = CLLocationManager.locationServicesEnabled()
      DispatchQueue.main.async {
        if !on { return result(FlutterError(code: "off", message: nil, details: nil)) }
        if self.state != "granted" { return result(FlutterError(code: "denied", message: nil, details: nil)) }
        self.looking.append(result)
        if self.looking.count > 1 { return }
        self.best = nil
        self.late = false
        self.turn += 1
        let now = self.turn
        self.manager.startUpdatingLocation()
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
          guard now == self.turn, !self.looking.isEmpty else { return }
          self.late = true
          if self.best != nil { self.finish() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
          if now == self.turn { self.finish() }
        }
      }
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    // (the phone may first repeat an old one)
    for l in locations where l.horizontalAccuracy >= 0 && l.timestamp.timeIntervalSinceNow > -60 {
      if best == nil || l.horizontalAccuracy <= best!.horizontalAccuracy { best = l }
    }
    if let b = best, late || b.horizontalAccuracy <= 30 { finish() }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    if (error as? CLError)?.code == .locationUnknown { return }   // (not yet: it keeps looking)
    finish()
  }

  private func finish() {
    if looking.isEmpty { return }
    manager.stopUpdatingLocation()
    let waiting = looking
    looking = []
    let answer: Any = best.map { ["lat": $0.coordinate.latitude, "lng": $0.coordinate.longitude, "acc": $0.horizontalAccuracy] as [String: Any] }
      ?? FlutterError(code: "notFound", message: nil, details: nil)
    waiting.forEach { $0(answer) }
  }

  /// "KG 11 Ave 5, Remera, Kigali"; nil without a network
  private func street(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard let lat = a["lat"] as? Double, let lng = a["lng"] as? Double else { return result(nil) }
    let locale = Locale(identifier: a["locale"] as? String ?? "en")
    coder.reverseGeocodeLocation(CLLocation(latitude: lat, longitude: lng), preferredLocale: locale) { found, _ in
      guard let p = found?.first else { return result(nil) }
      let road = p.thoroughfare.map { r in [r, p.subThoroughfare].compactMap { $0 }.joined(separator: " ") }
      var parts: [String] = []
      for s in [road, p.subLocality, p.locality ?? p.administrativeArea].compactMap({ $0 }) where !s.isEmpty && !parts.contains(s) { parts.append(s) }
      result(parts.isEmpty ? nil : parts.joined(separator: ", "))
    }
  }

  /// a newer search ends the one before
  private var searching: MKLocalSearch?

  /// Places and addresses by their name, the ones around the given place first.
  private func find(_ a: [String: Any], _ result: @escaping FlutterResult) {
    let words = (a["words"] as? String ?? "").trimmingCharacters(in: .whitespaces)
    if words.isEmpty { return result([]) }
    let ask = MKLocalSearch.Request()
    ask.naturalLanguageQuery = words
    if let lat = a["lat"] as? Double, let lng = a["lng"] as? Double {
      ask.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: lat, longitude: lng), latitudinalMeters: 50_000, longitudinalMeters: 50_000)
    }
    searching?.cancel()
    let search = MKLocalSearch(request: ask)
    searching = search
    search.start { answer, _ in
      result((answer?.mapItems ?? []).prefix(8).map { item -> [String: Any] in
        let p = item.placemark, name = item.name ?? p.name ?? ""
        let road = p.thoroughfare.map { r in [r, p.subThoroughfare].compactMap { $0 }.joined(separator: " ") }
        var parts: [String] = []
        for s in [road, p.subLocality, p.locality ?? p.administrativeArea, p.country].compactMap({ $0 }) where !s.isEmpty && s != name && !parts.contains(s) { parts.append(s) }
        return ["lat": p.coordinate.latitude, "lng": p.coordinate.longitude, "name": name, "address": parts.joined(separator: ", ")]
      })
    }
  }
}
