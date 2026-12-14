import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A4 Sign in (A4e = its errors). Members sign in with `login`; when that fails the same email and password are tried
/// as a team account (`teamLogin`), so the team uses the same screen.
class SignInViewModel extends OcFormModel {
  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();

  @override
  Map<String, List<String>> get serverErrors => const {'email': ['auth.err.email']};

  @override
  bool check() => keep('email', OcValidators.email(value('email'))) & keep('password', value('password').isEmpty ? 'auth.err.password' : null);

  Future<void> signIn() async {
    final ok = await submit(() async {
      final email = value('email'), password = value('password');
      try {
        await _session.signIn(email: email, password: password);
      } on OcError catch (member) {
        if (member.status != 400 && member.status != 401) rethrow;
        try {
          await _session.signInTeam(email: email, password: password);
        } on OcError {
          throw member;   // say what the member sign-in said
        }
      }
    });
    if (!ok) return;
    field('password').clear();
    locator<ToastService>().show(t('auth.welcome', {'name': _session.name ?? ''}), kind: OcToastKind.ok);
    await locator<StartService>().signedIn();
  }

  void forgot() => _nav.navigateToForgotPasswordView(email: value('email').trim());
  void signUp() => _nav.replaceWithSignUpView();
}
