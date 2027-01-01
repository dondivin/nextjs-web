import '../../constants/oc_brand.dart';
import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../app/app.locator.dart';
import '../../app/app.router.dart';
import '../../models/auth_flow.dart';
import '../../models/oc_error.dart';
import '../../services/api/generated/api_models.g.dart';
import '../../services/session_service.dart';
import '../../services/logger_service.dart';
import '../../services/config_service.dart';
import '../../services/page_note_service.dart';
import '../../services/start_service.dart';
import '../../services/transfer_service.dart';
import '../../utils/format.dart';
import '../../utils/web.dart';
import 'oc_wrong.dart';

/// Texts of the server for view models: `t('auth.email')` (docs/MOBILE-APP-DESIGN.md: every text comes from the server).
mixin OcTexts {
  ConfigService get _texts => locator<ConfigService>();
  String t(String key, [Map<String, Object> vars = const {}]) => _texts.t(key, vars);
  String raw(String key, [Map<String, Object> vars = const {}]) => _texts.raw(key, vars);

  /// a text about a group or a channel, in its own words (`ConfigService.roomText`)
  String roomText(ApiGroupKind? kind, String key, [Map<String, Object> vars = const {}]) => _texts.roomText(kind, key, vars);

  Future<void> privacyPolicy() async {
    if (!await OcWeb.open(_texts.privacyUrl)) locator<PageNoteService>().say(t('app.linkFailed'));
  }

  /// "Group · 24 members", "Channel · 1 follower"
  String groupSize(ApiGroupKind kind, int n) => roomText(kind, n == 1 ? 'groups.sub1' : 'groups.sub', {'kind': t('groups.kind.${kind.wire}'), 'n': OcFormat.count(n)});

  /// "Join" (open, or I am invited) or "Request to join"; a channel: "Follow" or "Ask to follow"
  String groupJoin(ApiGroup? g) => roomText(g?.kind, g?.status == ApiGroupStatus.invited || g?.join == ApiGroupJoin.open ? 'groups.join' : 'groups.requestJoin');

  /// a file on its way: "Preparing 40%", "2.1 MB of 3.4 MB"; null: it waits its turn
  String transferText(OcTransfer? now) => switch (now) {
        null => t('up.waiting'),
        OcTransfer(step: OcStep.preparing, :final part) => part == null ? t('up.preparing') : '${t('up.preparing')} ${(part * 100).round()}%',
        OcTransfer(step: OcStep.moving, :final done, :final total) => total == 0 ? OcFormat.size(done) : t('up.of', {'a': OcFormat.size(done), 'b': OcFormat.size(total)}),
        _ => t('up.finishing'),
      };
}

/// The base of every form screen's view model (A4, A5, A6, A8…): text controllers, an error per field, one notice
/// above the form, and the server's errors put under the field they are about.
abstract class OcFormModel extends BaseViewModel with OcTexts {
  /// the name of the app, from the server's site settings (the logo of the sign-in screens)
  String get siteName => OcBrand.name;

  final _controllers = <String, TextEditingController>{};

  /// errors under the fields (already translated), by field name
  final errors = <String, String>{};

  /// tells the page to go to the first field with an error (`OcPage(wrong: m.wrong)`)
  final wrong = OcWrong();

  /// an error that isn't about one field (A4e: "can't reach the server", "wrong code"). A screen whose only field the
  /// error is about ([noticeField]: the email, the code, the password) shows it under that field, with the red ring;
  /// any other form says it in the line of its page, over its button, until the next try. The last one stays here for the
  /// screen and the tests.
  String? get notice => _notice;
  String? _notice;
  set notice(String? message) {
    if (_notice != null && message == null && !ownNotice) locator<PageNoteService>().clear();
    _notice = message;
    if (message == null || ownNotice) return;
    final f = noticeField;
    if (f != null && _controllers.containsKey(f)) {
      errors[f] = message;
    } else {
      locator<PageNoteService>().say(message, stays: true);
    }
  }

  /// the field a general error of this screen is about (null: the page's line says it)
  String? get noticeField => null;

  /// a sheet or a dialog that draws [notice] itself
  bool get ownNotice => false;

  /// a screen that handles some failures its own way (true = handled, nothing is shown here)
  bool placeError(OcError e) => false;

  /// the text field [name] (made once, disposed with the model)
  TextEditingController field(String name) => _controllers.putIfAbsent(name, () {
        final c = TextEditingController();
        var last = '';
        // (a controller also speaks when only the cursor moves: an error stays until something is typed)
        return c
          ..addListener(() {
            if (c.text == last) return;
            last = c.text;
            _edited(name);
          });
      });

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
      if (errors.isNotEmpty) wrong.show();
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
      if (errors.isNotEmpty && !disposed) wrong.show();
    }
  }

  void _place(OcError e) {
    if (placeError(e)) return;
    // the name or password step took longer than 10 minutes after the code was accepted: start again at the email
    if (e.message != null && e.message == t('auth.err.expiredStep')) {
      locator<PageNoteService>().say(e.message!, leaving: true);
      locator<SessionService>().cancelCode();
      locator<NavigationService>().popUntil((r) => r.settings.name == Routes.signInView || r.isFirst);
      return;
    }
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
    if (_notice != null) notice = null;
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
    wrong.dispose();
    super.dispose();
  }
}

/// The pages of signing in (the code, the two-step password, the name, "use both?").
mixin OcSignInStep on OcFormModel {
  OcAuthFlow? _last;

  /// The sign-in this page is about. It is over as soon as the server says yes; the page keeps its words until it has left.
  OcAuthFlow? get flow => _last = locator<SessionService>().flow ?? _last;

  /// signed in: the button stays busy until the chats are there
  Future<void> enter() async {
    setBusy(true);
    try {
      await locator<StartService>().signedIn();
    } catch (_) {
      setBusy(false);
      rethrow;
    }
  }
}
