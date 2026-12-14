import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../../app/app.locator.dart';
import '../../models/oc_error.dart';
import '../../services/logger_service.dart';
import '../../services/config_service.dart';

/// Texts of the server for view models: `t('auth.email')` (docs/MOBILE-APP-DESIGN.md: every text comes from the server).
mixin OcTexts {
  ConfigService get _texts => locator<ConfigService>();
  String t(String key, [Map<String, Object> vars = const {}]) => _texts.t(key, vars);
  String raw(String key, [Map<String, Object> vars = const {}]) => _texts.raw(key, vars);
}

/// The base of every form screen's view model (A4, A5, A6, A8…): text controllers, an error per field, one notice
/// above the form, and the server's errors put under the field they are about.
abstract class OcFormModel extends BaseViewModel with OcTexts {
  final _controllers = <String, TextEditingController>{};

  /// errors under the fields (already translated), by field name
  final errors = <String, String>{};

  /// a message above the form (A4e) when it isn't about one field
  String? notice;

  /// the text field [name] (made once, disposed with the model)
  TextEditingController field(String name) => _controllers.putIfAbsent(name, () => TextEditingController()..addListener(() => _edited(name)));

  String value(String name) => field(name).text;

  /// Which field a server error is about: field name → the translation keys of its errors. The server answers with
  /// the translated text only, so it is matched against these texts.
  Map<String, List<String>> get serverErrors => const {};

  /// check the fields here (keys of the validators → [errors]); false = stop
  bool check();

  /// run [work] with the button busy; a failed call shows its error under its field, or as the notice
  Future<bool> submit(Future<void> Function() work) async {
    if (isBusy) return false;
    notice = null;
    errors.clear();
    if (!check()) {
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
