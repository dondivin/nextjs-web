import 'dart:async';

import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../common/oc_form_model.dart';

/// A4c The code: typed (6 digits, sent by itself when complete) or the sign-in link of the email opened on this phone
/// ([SessionService.link]). Then home, the two-step password, "use both?" (my main phone is signed in), or the new
/// account's name.
class SignInCodeViewModel extends OcFormModel {
  SignInCodeViewModel() {
    _session.addListener(_onSession);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => rebuildUi());
  }

  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();
  Timer? _tick;

  @override
  Map<String, List<String>> get serverErrors => const {'code': ['auth.err.codeFormat']};

  String get intro {
    final f = _session.flow;
    if (f == null) return '';
    return f.byEmail ? t('auth.codeIntroEmail', {'email': f.email}) : t('auth.codeIntroDevice', {'device': f.device ?? '?'});
  }

  bool get onOtherDevice => _session.flow?.byEmail == false;

  /// seconds before a new code can be asked (0: now)
  int get resendIn {
    final at = _session.flow?.resendAt;
    if (at == null) return 0;
    final s = at.difference(DateTime.now()).inMilliseconds;
    return s <= 0 ? 0 : (s / 1000).ceil();
  }

  DateTime? _sentAt;
  static const _saidFor = Duration(seconds: 4);
  bool get justSent => _sentAt != null && DateTime.now().difference(_sentAt!) < _saidFor;

  String get resendLabel => justSent ? t('auth.codeSent') : resendIn > 0 ? t('auth.resendIn', {'s': resendIn}) : t('auth.resend');

  @override
  String? get noticeField => 'code';

  @override
  bool check() => keep('code', RegExp(r'^\d{6}$').hasMatch(value('code').trim()) ? null : 'auth.err.codeFormat');

  /// typed: sent as soon as the 6 digits are there
  void typed(String v) {
    if (RegExp(r'^\d{6}$').hasMatch(v.trim())) unawaited(verify());
  }

  Future<void> verify() => _next(() => _session.verifyCode(code: value('code').trim()), checkFields: true);

  /// the sign-in link opened on this phone
  void _onSession() {
    final link = _session.takeLink();
    if (link != null) unawaited(_next(() => _session.verifyCode(link: link), checkFields: false));
  }

  Future<void> _next(Future<ApiAuthStepNext> Function() step, {required bool checkFields}) async {
    var next = ApiAuthStepNext.unknown;
    final ok = await submit(() async => next = await step(), checks: checkFields);
    if (!ok) return;
    switch (next) {
      case ApiAuthStepNext.done:
        await locator<StartService>().signedIn();
      case ApiAuthStepNext.password:
        await _nav.navigateToSignInPasswordView();
      case ApiAuthStepNext.devices:
        await _nav.navigateToSignInDevicesView();
      case ApiAuthStepNext.nameValue:
        await _nav.navigateToSignUpView();
      case ApiAuthStepNext.unknown:
        notice = t('auth.err.generic');
        rebuildUi();
    }
  }

  Future<void> resend() async {
    if (resendIn > 0) return;
    if (await submit(() => _session.resendCode(), checks: false)) _sent();
  }

  Future<void> byEmail() async {
    if (await submit(() => _session.resendCode(byEmail: true), checks: false)) _sent();
  }

  /// the button itself says it for a moment, then counts down to the next one
  void _sent() {
    _sentAt = DateTime.now();
    rebuildUi();
  }

  void otherEmail() {
    _session.cancelCode();
    _nav.back();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _session.removeListener(_onSession);
    super.dispose();
  }
}
