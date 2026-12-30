import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A4p The two-step password, after a right code. "Forgot it?": removed in 7 days unless the signed-in phone stops it.
class SignInPasswordViewModel extends OcFormModel {
  final _session = locator<SessionService>();

  /// shown after "Forgot it?"
  String? info;

  String? get hint {
    final h = _session.flow?.hint;
    return h == null || h.isEmpty ? null : t('auth.twoStepHint', {'hint': h});
  }

  @override
  String? get noticeField => 'password';

  @override
  bool check() => keep('password', value('password').isEmpty ? 'auth.err.password' : null);

  Future<void> submitPassword() async {
    var next = ApiAuthStepNext.unknown;
    if (!await submit(() async => next = await _session.twoStep(value('password')))) return;
    field('password').clear();
    if (next == ApiAuthStepNext.devices) return locator<NavigationService>().navigateToSignInDevicesView();
    locator<ToastService>().show(t('auth.welcome', {'name': _session.name ?? ''}), kind: OcToastKind.ok);
    await locator<StartService>().signedIn();
  }

  Future<void> forgot() async {
    DateTime? at;
    if (!await submit(() async => at = await _session.forgotTwoStep(), checks: false)) return;
    final d = at;
    info = t('auth.twoStepForgotDone', {'date': d == null ? '' : OcFormat.dateTime(d)});
    locator<ToastService>().show(info!, kind: OcToastKind.ok);
    rebuildUi();
  }
}
