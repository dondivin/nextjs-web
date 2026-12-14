import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/session_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/gradient.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// F2 Edit profile: name, colours, remove the photo (adding one comes with the photo picker).
class EditProfileViewModel extends OcFormModel {
  EditProfileViewModel() {
    field('name').text = locator<SessionService>().name ?? '';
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

  @override
  Map<String, List<String>> get serverErrors => const {'name': ['auth.err.nameTaken', 'auth.err.nameNotAllowed', 'auth.err.username', 'auth.err.name']};

  @override
  bool check() => keep('name', OcValidators.name(value('name')));

  Future<void> save() async {
    final clean = OcValidators.cleanName(value('name'));
    final ok = await submit(() => chat.saveProfile(name: clean, gradient: gradient, removePhoto: removePhoto));
    if (!ok) return;
    locator<ToastService>().show(t('auth.profileSaved'), kind: OcToastKind.ok);
    locator<NavigationService>().back();
  }
}
