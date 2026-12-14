import 'dart:async';

import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/session_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A7 Reset status (A7d declined, A7x expired): asks the server on open and every 20 s while the screen is shown;
/// approved → A8 at once.
class ResetStatusViewModel extends OcFormModel {
  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();
  Timer? _poll;

  static const every = Duration(seconds: 20);

  ApiResetStatusResultStatus status = ApiResetStatusResultStatus.pending;

  String get email => _session.pendingReset?.email ?? '';
  String get askedAt => _session.pendingReset == null ? '' : OcFormat.time(_session.pendingReset!.at);
  bool get waiting => status == ApiResetStatusResultStatus.pending;

  @override
  bool check() => true;

  Future<void> open() async {
    await refresh();
    _poll = Timer.periodic(every, (_) => refresh());
  }

  Future<void> refresh() async {
    try {
      final st = await _session.resetStatus();
      notice = null;
      if (st == null) return _leave();
      status = st;
      if (st == ApiResetStatusResultStatus.approved) {
        _poll?.cancel();
        await _nav.replaceWithNewPasswordView();
        return;
      }
      if (st == ApiResetStatusResultStatus.done) {
        await _session.dropReset();
        return _leave();
      }
    } on OcError catch (e) {
      notice = e.offline ? t('chat.offline') : (e.message ?? t('auth.err.generic'));
    }
    rebuildUi();
  }

  /// waiting: forget the request on this phone
  Future<void> cancel() async {
    _poll?.cancel();
    final email = this.email;
    await _session.dropReset();
    locator<ToastService>().show(t('auth.reset.cancelled'), kind: OcToastKind.ok);
    await _nav.replaceWithForgotPasswordView(email: email);
  }

  /// declined / expired: a new request, same email
  Future<void> again() async {
    _poll?.cancel();
    final email = this.email;
    await _session.dropReset();
    await _nav.replaceWithForgotPasswordView(email: email);
  }

  Future<void> ok() async {
    if (!waiting) await _session.dropReset();
    await _leave();
  }

  Future<void> _leave() async {
    _poll?.cancel();
    await _nav.clearStackAndShow(Routes.welcomeView);
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }
}
