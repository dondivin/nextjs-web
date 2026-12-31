import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../constants/oc_env.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/backup_service.dart';
import '../../../services/break_service.dart';
import '../../../services/app_lock_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/devices_service.dart';
import '../../../services/config_service.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/theme_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

/// F1 Account: me, look and feel, privacy, more, sign out.
class AccountViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();
  final _session = locator<SessionService>();
  final _theme = locator<ThemeService>();
  final _config = locator<ConfigService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _session, _theme, _config, _break, _backup];

  String get name => _session.name ?? '';
  String get email => chat.me?.email ?? '';
  String? get gradient => chat.uid == null ? null : chat.profiles[chat.uid]?.gradient;
  String? get photo {
    final u = chat.uid == null ? null : chat.profiles[chat.uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  String get themeName => _theme.palette.label;   // (the style's name is a design word; the theme page shows it)
  String get language => _config.config?.languages.where((l) => l.code == _config.locale).firstOrNull?.nativeName ?? _config.locale;
  String get policy => switch (chat.pmPolicy) {
        ApiMePmPolicy.everyone => t('pm.policy.everyone'),
        ApiMePmPolicy.nobody => t('app.pm.nobody'),
        _ => t('pm.policy.request'),
      };
  int get blocked => chat.blockedPeople.length;
  int get requests => chat.requests.length;
  bool get devTools => OcEnv.devTools;

  void editProfile() => _nav.navigateToEditProfileView();
  void theme() => _nav.navigateToAppearanceView();
  void bubbles() => _nav.navigateToAppearanceView(chats: true);
  void wallpaper() => _nav.navigateToWallpaperView();
  void languages() => _nav.navigateToLanguageView();
  String get lockValue => t(locator<AppLockService>().on ? 'app.security.on' : 'app.security.off');
  Future<void> appLock() async {
    await _nav.navigateToAppLockView();
    rebuildUi();
  }
  void lastSeen() => _nav.navigateToLastSeenView();
  void whoCanMessage() => _nav.navigateToWhoCanMessageView();
  void requestsScreen() => _nav.navigateToRequestsView();
  void blockedScreen() => _nav.navigateToBlockedView();
  void notifications() => _nav.navigateToNotificationSettingsView();

  // ---- I7 take a break ----
  final _break = locator<BreakService>();
  String? get breakValue => _break.on ? t('app.breakAccount', {'time': OcFormat.until(_break.until!, BreakService.now())}) : null;
  /// on a break already: back to the chat list, where it can be ended
  void takeBreak() {
    if (_break.on) {
      locator<StartService>().home();
    } else {
      _nav.navigateToTakeBreakView();
    }
  }
  void terms() => _nav.navigateToTermsView();
  String get termsTitle => ConfigService.plain(raw('terms.title'));
  void help() => _nav.navigateToConversationView(roomId: OcRoomIds.support);
  void gallery() => _nav.navigateToFoundationsView();

  void deleteAccount() => _nav.navigateToDeleteAccountView();
  // ---- chat backup ----
  final _backup = locator<BackupService>();
  String? get backupValue => _backup.on ? t('app.security.on') : null;
  void backupScreen() => _nav.navigateToBackupView();

  void dataScreen() => _nav.navigateToDataStorageView();
  void securityScreen() => _nav.navigateToSecurityView();

  // J1 my teams, I2 my predictions
  String? get teamsValue => chat.myTeams.isEmpty ? null : chat.myTeams.length == 1 ? chat.myTeams.first : '${chat.myTeams.length}';
  void teamsScreen() => _nav.navigateToPickTeamsView();
  void predictionsScreen() => _nav.navigateToPredictionsView();

  /// who sees my stories, and whose stories I muted (also from the + on My story)
  void storyPrivacy() => _nav.navigateToStoryPrivacyView();

  // I5 saved messages
  int get savedCount => chat.saved.length;
  void savedScreen() => _nav.navigateToSavedView();

  /// always asked first: it is one tap at the end of a long page, and it empties this phone
  Future<void> signOut() async {
    Future<bool> ask(String title, String text) async {
      final r = await locator<DialogService>().showCustomDialog(
        variant: DialogType.confirm,
        title: t(title),
        description: t(text),
        mainButtonTitle: t('auth.signOut'),
        secondaryButtonTitle: t('search.cancel'),
        data: true,
      );
      return r?.confirmed == true;
    }

    // the main phone takes the others with it
    final devices = locator<DevicesService>(), others = devices.several && !devices.linked;
    if (others && !await ask('app.devices.leaveTitle', 'app.devices.leaveText')) return;
    // signing out empties this phone: private chats must be in a backup first, or the member says so
    final safe = await runBusyFuture(_backup.safeToLeave());
    if (!safe && !await ask('app.backup.outTitle', 'app.backup.outText')) return;
    if (safe && !others && !await ask('app.signOut.title', 'app.signOut.text')) return;
    await runBusyFuture(_session.signOut());
    await locator<StartService>().signedOut();
  }
}
