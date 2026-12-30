import 'dart:async';

import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.dialogs.dart';
import '../app/app.locator.dart';
import '../ui/widgets/common/oc_toast.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'config_service.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'session_service.dart';
import 'start_service.dart';
import 'toast_service.dart';

/// Sign-in security on the phone that is signed in (docs/CHAT-MOBILE-API.md §8.11):
/// - `authCode`: someone is signing in to this account on another device: show the code, with "It wasn't me"
///   (`auth-deny`);
/// - `signedOut { reason }`: this device is signed out at once, and says why: the account moved to another one
///   (`replaced`), or the main phone signed this one (`removed`) or itself (`main`) out.
/// And J10 Security: the two-step password (on, change, off, stop a pending removal) and the devices.
class SecurityService with ListenableServiceMixin {
  SecurityService() {
    listenToReactiveValues([_state, _devices]);
  }

  final _log = locator<LoggerService>();
  OcApi get _api => locator<ApiService>().api;

  final _state = ReactiveValue<ApiSecurityResult?>(null);
  final _devices = ReactiveValue<ApiDevicesResult?>(null);

  /// the two-step password as the server has it (null until [load])
  ApiSecurityResult? get state => _state.value;

  /// this device, my others and the earlier ones (null until [load])
  ApiDevicesResult? get devices => _devices.value;

  /// a pending "forgot my two-step password": when it will be removed
  DateTime? get resetAt => state?.resetAt == null ? null : DateTime.fromMillisecondsSinceEpoch(state!.resetAt!);

  /// read both (throws [OcError])
  Future<void> load() async {
    final r = await Future.wait([_api.security(), _api.devices()]);
    _state.value = r[0] as ApiSecurityResult;
    _devices.value = r[1] as ApiDevicesResult;
  }

  /// turn on, or change ([current] needed when it is on)
  Future<void> setTwoStep({required String password, String? hint, String? current}) async {
    final r = await _api.twoStepSet(ApiTwoStepSetInput(password: password, hint: hint == null || hint.trim().isEmpty ? null : hint.trim(), current: current));
    _state.value = ApiSecurityResult(email: state?.email, twoStep: r.twoStep, hint: r.hint, resetAt: null);
  }

  Future<void> twoStepOff(String current) async {
    await _api.twoStepOff(ApiTwoStepOffInput(current: current));
    _state.value = ApiSecurityResult(email: state?.email, twoStep: false, hint: null, resetAt: null);
  }

  /// "it wasn't me": the pending removal stops
  Future<void> cancelReset() async {
    await _api.twoStepResetCancel();
    final s = state;
    if (s != null) _state.value = ApiSecurityResult(email: s.email, twoStep: s.twoStep, hint: s.hint, resetAt: null);
  }

  /// on sign-out
  void forget() {
    _state.value = null;
    _devices.value = null;
  }
  StreamSubscription<ApiStreamEvent>? _sub;

  String _t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);

  /// follow the stream (once, at start-up)
  void attach() => _sub ??= locator<LiveService>().events.listen(_onEvent);

  void _onEvent(ApiStreamEvent e) {
    if (e is ApiAuthCodeEvent) unawaited(_showCode(e));
    if (e is ApiSignedOutEvent) unawaited(_out(e));
  }

  Future<void> _showCode(ApiAuthCodeEvent e) async {
    final r = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: _t('auth.codeRequestTitle', {'device': e.device.name}),
      description: ConfigService.plain(locator<ConfigService>().raw('auth.codeRequestText', {'code': e.code})),
      mainButtonTitle: _t('auth.notMe'),
      secondaryButtonTitle: _t('md.close'),
      data: true,
    );
    if (r?.confirmed != true) return;
    try {
      await locator<ApiService>().api.authDeny(ApiAuthDenyInput(id: e.id));
      locator<ToastService>().show(_t('auth.denied'), kind: OcToastKind.ok);
    } catch (err) {
      _log.warn('security: sign-in not refused', err);
      locator<ToastService>().show(_t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  Future<void> _out(ApiSignedOutEvent e) async {
    final session = locator<SessionService>();
    if (!session.signedIn) return;
    locator<ToastService>().show(
      switch (e.reason) {
        ApiSignedOutEventReason.removed => _t('app.devices.outByMain'),
        ApiSignedOutEventReason.main => _t('app.devices.outWithMain'),
        _ => _t('auth.replaced', {'device': e.device.name}),
      },
      kind: OcToastKind.info,
      leaving: true,
    );
    await session.ended();   // (the token already stopped working: no logout call)
    await locator<StartService>().signedOut();
  }
}
