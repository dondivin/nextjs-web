import 'dart:math' as math;

import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/api/generated/api_client.g.dart' show OcUpload;
import '../../../services/chat_service.dart';
import '../../../services/logger_service.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/gradient.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';
import '../../common/profile_photo.dart';
import '../../widgets/common/oc_toast.dart';

/// A5 Create account (A5e = its errors), after a right code for an email with no account (`auth-name`): name, colours
/// of the avatar and the Terms and agreements (no age limit: it is a chat with football scores, not betting). Ticking the box records the agreement too (`rules` right after)
/// again. Also a @username, ready-made from the name until it is typed over (shuffle = another one), an optional
/// about and an optional photo (uploaded once the account exists).
class SignUpViewModel extends OcFormModel {
  SignUpViewModel() {
    field('name').addListener(_follow);
  }

  final _session = locator<SessionService>();
  final _nav = locator<NavigationService>();

  String gradient = OcGradient.random();
  bool agreed = false;

  /// the photo picked here, sent after the account is made
  OcUpload? photo;

  /// the last ready-made @username; while the field still shows it, it follows the name
  String _made = '';
  int _digits = 100 + math.Random().nextInt(900);

  void _follow() {
    final now = value('username');
    if (now.isNotEmpty && now != _made) return; // typed by the person: leave it
    _made = value('name').trim().isEmpty ? '' : OcValidators.suggestUsername(value('name'), digits: _digits);
    if (now != _made) field('username').text = _made;
  }

  /// another ready-made @username
  void suggest() {
    _digits = 100 + math.Random().nextInt(900);
    _made = OcValidators.suggestUsername(value('name'), digits: _digits);
    field('username').text = _made;
    errors.remove('username');
    rebuildUi();
  }

  Future<void> pickPhoto() async {
    final file = await pickProfilePhoto();
    if (file == null) return;
    photo = file;
    rebuildUi();
  }

  void dropPhoto() {
    photo = null;
    rebuildUi();
  }

  @override
  Map<String, List<String>> get serverErrors => const {
        'name': ['auth.err.nameTaken', 'auth.err.nameNotAllowed', 'auth.err.username', 'auth.err.name'],
        'username': ['auth.err.handle', 'auth.err.usernameTaken'],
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
      keep('name', OcValidators.name(value('name'))) &
      // (left empty: the server makes one)
      keep('username', value('username').trim().isEmpty ? null : OcValidators.username(value('username'))) &
      keep('agree', agreed ? null : 'app.err.agree');

  Future<void> create() async {
    final handle = OcValidators.cleanUsername(value('username'));
    final about = value('about').trim();
    final ok = await submit(() => _session.finishName(
          name: OcValidators.cleanName(value('name')),
          username: handle.isEmpty ? null : handle,
          about: about.isEmpty ? null : about,
          gradient: gradient,
        ));
    if (!ok) return;
    final file = photo;
    if (file != null) {
      try {
        await locator<ChatService>().uploadPhoto(file);
      } catch (e) {
        locator<LoggerService>().warn('sign up: photo not sent; it can be added in Edit profile', e);
      }
    }
    try {
      await _session.acceptRules();
    } catch (e) {
      locator<LoggerService>().warn('sign up: rules not saved; A9 will ask', e);
    }
    locator<ToastService>().show(t('auth.welcome', {'name': _session.name ?? ''}), kind: OcToastKind.ok);
    await locator<StartService>().signedIn();
  }

  void terms() => _nav.navigateToTermsView();
}

