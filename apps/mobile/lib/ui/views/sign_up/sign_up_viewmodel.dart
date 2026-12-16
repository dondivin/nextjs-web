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

/// A5 Create account (A5e = its errors), after a right code for an email with no account (`auth-name`): name, colours
/// of the avatar and the house rules (no age limit: it is a chat with football scores, not betting). Ticking the box accepts the rules too (`rules` right after), so A9 doesn't ask
/// again. Adding a photo comes with the photo picker (C6).
class SignUpViewModel extends OcFormModel {
  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();

  String gradient = OcGradient.random();
  bool agreed = false;

  @override
  Map<String, List<String>> get serverErrors => const {
        'name': ['auth.err.nameTaken', 'auth.err.nameNotAllowed', 'auth.err.username', 'auth.err.name'],
      };

  /// the address the code went to
  String get email => _session.flow?.email ?? '';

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
      keep('name', OcValidators.name(value('name'))) & keep('agree', agreed ? null : 'app.err.agree');

  Future<void> create() async {
    final ok = await submit(() => _session.finishName(name: OcValidators.cleanName(value('name')), gradient: gradient));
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
}
