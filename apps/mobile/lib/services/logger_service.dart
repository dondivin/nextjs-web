import 'dart:developer' as developer;

/// The app's log (never `print`). In debug builds it shows in the IDE console; nothing is sent anywhere.
class LoggerService {
  void info(String message) => developer.log(message, name: 'oc');
  void warn(String message, [Object? error]) => developer.log(message, name: 'oc', level: 900, error: error);
  void error(String message, [Object? error, StackTrace? stack]) => developer.log(message, name: 'oc', level: 1000, error: error, stackTrace: stack);
}
