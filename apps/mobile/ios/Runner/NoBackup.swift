import Flutter
import Foundation

/// A folder, with everything in it, stays out of the iCloud and computer backups (lib/services/oc_no_backup.dart).
enum NoBackup {
  static func listen(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "talkbie/no_backup", binaryMessenger: messenger).setMethodCallHandler { call, result in
      guard call.method == "exclude", let path = call.arguments as? String else { return result(FlutterMethodNotImplemented) }
      var url = URL(fileURLWithPath: path, isDirectory: true), values = URLResourceValues()
      values.isExcludedFromBackup = true
      do {
        try url.setResourceValues(values)
        result(nil)
      } catch {
        result(FlutterError(code: "no_backup", message: error.localizedDescription, details: nil))
      }
    }
  }
}
