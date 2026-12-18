import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/session_service.dart';
import '../../../services/toast_service.dart';
import '../../../models/oc_error.dart';
import '../../../utils/gradient.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';
import '../../common/profile_photo.dart';
import '../../widgets/common/oc_toast.dart';

/// F2 Edit profile: photo (add, change, remove), name, @username, about and colours.
class EditProfileViewModel extends OcFormModel {
  EditProfileViewModel() {
    field('name').text = locator<SessionService>().name ?? '';
    field('username').text = _me?.username ?? '';
    field('about').text = _me?.about ?? '';
    gradient = _me?.gradient ?? OcGradient.random();
  }

  final chat = locator<ChatService>();

  ApiProfile? get _me => chat.uid == null ? null : chat.profiles[chat.uid];

  late String gradient;
  bool removePhoto = false;

  String? get photo {
    if (removePhoto) return null;
    final u = chat.uid == null ? null : chat.profiles[chat.uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  String get name => value('name').trim().isEmpty ? '?' : value('name');

  void shuffle() {
    gradient = OcGradient.random();
    removePhoto = photo != null || removePhoto;
    rebuildUi();
  }

  void dropPhoto() {
    removePhoto = true;
    rebuildUi();
  }

  bool photoBusy = false;

  /// library or camera → square crop → uploaded at once (Save is for the texts)
  Future<void> pickPhoto() async {
    final file = await pickProfilePhoto();
    if (file == null) return;
    photoBusy = true;
    rebuildUi();
    try {
      await chat.uploadPhoto(file);
      removePhoto = false;
      locator<ToastService>().show(t('profile.photoSaved'), kind: OcToastKind.ok);
    } catch (e) {
      locator<ToastService>().show(e is OcError ? (e.offline ? t('chat.offline') : e.message ?? t('auth.err.generic')) : t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      photoBusy = false;
      rebuildUi();
    }
  }

  void suggest() {
    field('username').text = OcValidators.suggestUsername(value('name'));
    errors.remove('username');
    rebuildUi();
  }

  @override
  Map<String, List<String>> get serverErrors => const {
        'name': ['auth.err.nameTaken', 'auth.err.nameNotAllowed', 'auth.err.username', 'auth.err.name'],
        'username': ['auth.err.handle', 'auth.err.usernameTaken'],
      };

  @override
  bool check() =>
      keep('name', OcValidators.name(value('name'))) &
      // (an old account the seed has not given one yet may leave it empty)
      keep('username', value('username').trim().isEmpty && (_me?.username ?? '').isEmpty ? null : OcValidators.username(value('username')));

  Future<void> save() async {
    final clean = OcValidators.cleanName(value('name'));
    final handle = OcValidators.cleanUsername(value('username'));
    final about = value('about').trim();
    final ok = await submit(() async {
      // the @username and about first, sent at once: a taken one is said under its field
      if (handle != (_me?.username ?? '') || about != (_me?.about ?? '')) await chat.saveHandle(username: handle, about: about);
      await chat.saveProfile(name: clean, gradient: gradient, removePhoto: removePhoto);
    });
    if (!ok) return;
    locator<ToastService>().show(t('auth.profileSaved'), kind: OcToastKind.ok);
    locator<NavigationService>().back();
  }
}
