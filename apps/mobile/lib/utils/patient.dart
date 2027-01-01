import '../models/oc_error.dart';

/// How long [ocPatient] goes on, and how long it waits between two tries (tests make them short).
class OcPatience {
  OcPatience._();
  static Duration until = const Duration(seconds: 25), every = const Duration(milliseconds: 800);
}

/// [ask] the server, again and again while there is no network ([OcError.offline]): a phone that was asleep has none for
/// the first seconds. Stops when [whileTrue] says nobody waits for it any more. Any other error is thrown at once.
Future<T> ocPatient<T>(Future<T> Function() ask, {required bool Function() whileTrue}) async {
  final since = Stopwatch()..start();
  while (true) {
    try {
      return await ask();
    } on OcError catch (e) {
      if (!e.offline || since.elapsed > OcPatience.until) rethrow;
      await Future<void>.delayed(OcPatience.every);
      if (!whileTrue()) rethrow;
    }
  }
}
