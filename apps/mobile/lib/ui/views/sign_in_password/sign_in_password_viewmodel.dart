import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/session_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

/// A4p The two-step password, after a right code. "Forgot it?": removed in 7 days unless the signed-in phone stops it.
class SignInPasswordViewModel extends OcFormModel with OcSignInStep {
  final _session = locator<SessionService>();

  /// "Forgot it?" was asked, now or on another day: when the password goes
  String? get info {
    final at = flow?.resetAt;
    return at == null ? null : t('auth.twoStepForgotDone', {'date': OcFormat.dateTime(at)});
  }

  String? get hint {
    final h = flow?.hint;
    return h == null || h.isEmpty ? null : t('auth.twoStepHint', {'hint': h});
  }

  @override
  String? get noticeField => 'password';

  @override
  bool check() => keep('password', value('password').isEmpty ? 'auth.err.password' : null);

  Future<void> submitPassword() async {
    var next = ApiAuthStepNext.unknown;
    if (!await submit(() async => next = await _session.twoStep(value('password')))) return;
    if (next == ApiAuthStepNext.devices) {
      field('password').clear();
      return locator<NavigationService>().navigateToSignInDevicesView();
    }
    await enter();
  }

  /// asked first: it takes a lock off the account
  Future<void> forgot() async {
    final r = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: t('auth.twoStepForgotAsk'),
      description: t('auth.twoStepForgotText'),
      mainButtonTitle: t('auth.twoStepForgotYes'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (r?.confirmed == true) await submit(_session.forgotTwoStep, checks: false);
  }
}
