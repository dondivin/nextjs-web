import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/story_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// Story privacy: who my stories are hidden from, and whose stories I muted. The phone's copy shows at once.
class StoryPrivacyViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();
  final _stories = locator<StoryService>();
  final _nav = locator<NavigationService>();
  final _toast = locator<ToastService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  ApiStorySettingsResult? settings;
  List<String> get hidden => settings?.hidden ?? const [];
  List<String> get muted => settings?.muted ?? const [];

  Future<void> load() async {
    settings ??= await _stories.keptSettings();
    rebuildUi();
    try {
      settings = await _stories.settings();
    } on OcError {
      // offline: what the phone has stays
    }
    rebuildUi();
  }

  String name(String uid) => chat.nameOf(uid);
  String? gradient(String uid) => chat.personPicture(uid).gradient;
  String? photo(String uid) => chat.personPicture(uid).photo;

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
      settings = await _stories.settings();
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
    rebuildUi();
  }

  /// choose more people to hide my stories from
  Future<void> addHidden() async {
    final r = await _nav.navigateToStoryPeopleView(title: t('stories.hiddenFrom'), selected: hidden);
    if (r is! List<String>) return;
    final before = hidden.toSet(), after = r.toSet();
    await _guard(() async {
      for (final u in after.difference(before)) {
        await _stories.hide(u, true);
      }
      for (final u in before.difference(after)) {
        await _stories.hide(u, false);
      }
    });
  }

  Future<void> show(String uid) => _guard(() => _stories.hide(uid, false));
  Future<void> unmute(String uid) => _guard(() => _stories.mute(uid, false));
}
