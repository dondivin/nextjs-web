import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/session_service.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';

/// A4 Sign in (A4e = its errors): the email, then a code (by email, or shown on the device signed in now). The same
/// screen creates an account: the server tells a new email after the code (a name comes next). The team does not sign in
/// here: it works in the back office.
class SignInViewModel extends OcFormModel {
  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();

  @override
  Map<String, List<String>> get serverErrors => const {'email': ['auth.err.email']};

  @override
  String? get noticeField => 'email';

  @override
  bool check() => keep('email', OcValidators.email(value('email')));

  Future<void> sendCode() async {
    final ok = await submit(() => _session.startCode(value('email')));
    if (ok) await _nav.navigateToSignInCodeView();
  }
}
