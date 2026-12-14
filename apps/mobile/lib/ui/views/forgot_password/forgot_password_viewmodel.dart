import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/session_service.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';

/// A6 Forgot password: there is no email service; the request goes to the team (back office). It is kept on this
/// phone, then A7 follows it.
class ForgotPasswordViewModel extends OcFormModel {
  ForgotPasswordViewModel({String? email}) {
    if (email != null) field('email').text = email;
  }

  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();

  @override
  Map<String, List<String>> get serverErrors => const {'email': ['auth.err.email', 'auth.err.tooManyRequests']};

  @override
  bool check() => keep('email', OcValidators.email(value('email')));

  Future<void> send() async {
    final ok = await submit(() => _session.askReset(email: value('email'), note: value('note')));
    if (ok) await _nav.replaceWithResetStatusView();
  }
}
