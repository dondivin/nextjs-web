import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/logger_service.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/gradient.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A5 Create account (A5e = its errors): name, colours of the avatar, email, password, 18+ and house rules.
/// Ticking the box accepts the rules too (`rules` right after `signup`), so A9 doesn't ask again.
/// Adding a photo comes with the photo picker (C6).
class SignUpViewModel extends OcFormModel {
  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();

  String gradient = OcGradient.random();
  bool agreed = false;

  @override
  Map<String, List<String>> get serverErrors => const {
        'name': ['auth.err.nameTaken', 'auth.err.nameNotAllowed', 'auth.err.username', 'auth.err.name'],
        'email': ['auth.err.emailTaken', 'auth.err.email'],
        'password': ['auth.err.password'],
      };

  /// the avatar shows the name as it is typed
  String get name => value('name').trim().isEmpty ? '?' : value('name');

  void shuffle() {
    gradient = OcGradient.random();
    rebuildUi();
  }

  void setAgreed(bool v) {
    agreed = v;
    errors.remove('agree');
    rebuildUi();
  }

  @override
  bool check() =>
      keep('name', OcValidators.name(value('name'))) &
      keep('email', OcValidators.email(value('email'))) &
      keep('password', OcValidators.password(value('password'))) &
      keep('agree', agreed ? null : 'app.err.agree');

  Future<void> create() async {
    final ok = await submit(() => _session.signUp(name: OcValidators.cleanName(value('name')), email: value('email'), password: value('password'), gradient: gradient));
    if (!ok) return;
    try {
      await _session.acceptRules();
    } catch (e) {
      locator<LoggerService>().warn('sign up: rules not saved; A9 will ask', e);
    }
    locator<ToastService>().show(t('auth.welcome', {'name': _session.name ?? ''}), kind: OcToastKind.ok);
    await locator<StartService>().signedIn();
  }

  void rules() => _nav.navigateToHouseRulesView();
  void signIn() => _nav.replaceWithSignInView();
}
