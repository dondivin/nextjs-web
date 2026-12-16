import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../app/app.locator.dart';
import '../../models/oc_error.dart';
import '../../services/logger_service.dart';
import '../../services/config_service.dart';
import '../../services/toast_service.dart';
import '../widgets/common/oc_toast.dart';

/// Texts of the server for view models: `t('auth.email')` (docs/MOBILE-APP-DESIGN.md: every text comes from the server).
mixin OcTexts {
  ConfigService get _texts => locator<ConfigService>();
  String t(String key, [Map<String, Object> vars = const {}]) => _texts.t(key, vars);
  String raw(String key, [Map<String, Object> vars = const {}]) => _texts.raw(key, vars);
}

/// The base of every form screen's view model (A4, A5, A6, A8…): text controllers, an error per field, one notice
/// above the form, and the server's errors put under the field they are about.
abstract class OcFormModel extends BaseViewModel with OcTexts {
  /// the name of the app, from the server's site settings (the logo of the sign-in screens)
  String get siteName => locator<ConfigService>().config?.siteName ?? 'TalkBie';

  final _controllers = <String, TextEditingController>{};

  /// errors under the fields (already translated), by field name
  final errors = <String, String>{};

  /// an error that isn't about one field (A4e: "can't reach the server", "wrong code"). A form with a single field shows
  /// it under that field, with the red ring; a form with several shows it as a toast that slides down from the top.
  /// The last one stays here for the screen and the tests.
  String? get notice => _notice;
  String? _notice;
  set notice(String? message) {
    _notice = message;
    if (message == null) return;
    if (_controllers.length == 1) {
      errors[_controllers.keys.single] = message;
    } else {
      locator<ToastService>().show(message, kind: OcToastKind.bad);
    }
  }

  /// the text field [name] (made once, disposed with the model)
  TextEditingController field(String name) => _controllers.putIfAbsent(name, () => TextEditingController()..addListener(() => _edited(name)));

  String value(String name) => field(name).text;

  /// Which field a server error is about: field name → the translation keys of its errors. The server answers with
  /// the translated text only, so it is matched against these texts.
  Map<String, List<String>> get serverErrors => const {};

  /// check the fields here (keys of the validators → [errors]); false = stop
  bool check();

  /// run [work] with the button busy; a failed call shows its error under its field, or as the notice. [checks]:
  /// check the fields first.
  Future<bool> submit(Future<void> Function() work, {bool checks = true}) async {
    if (isBusy) return false;
    notice = null;
    errors.clear();
    if (checks && !check()) {
      rebuildUi();
      return false;
    }
    setBusy(true);
    try {
      await work();
      return true;
    } on OcError catch (e) {
      _place(e);
      return false;
    } catch (e, s) {
      // an answer the app can't read (a newer server?) or a bug: never leave the button spinning
      locator<LoggerService>().error('form failed', e, s);
      notice = t('auth.err.generic');
      return false;
    } finally {
      setBusy(false);
    }
  }

  void _place(OcError e) {
    final msg = e.offline ? t('chat.offline') : (e.message ?? t('auth.err.generic'));
    for (final entry in serverErrors.entries) {
      if (entry.value.any((k) => t(k) == msg)) {
        errors[entry.key] = msg;
        return;
      }
    }
    notice = msg;
  }

  void _edited(String name) {
    if (errors.remove(name) != null) rebuildUi();
  }

  /// a validator's key → the error under [name]; returns whether the value is fine
  bool keep(String name, String? key) {
    if (key == null) return true;
    errors[name] = t(key);
    return false;
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }
}
