import 'dart:async';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/oc_error.dart';
import '../ui/widgets/common/oc_toast.dart';
import '../utils/version.dart';
import 'break_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'deep_link_service.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'security_service.dart';
import 'call_service.dart';
import 'push_service.dart';
import 'story_service.dart';
import 'session_service.dart';
import 'toast_service.dart';

/// Where the app goes: at start (A1) and after every way of signing in (A4 code, A4p two-step, A5 new account, A4t
/// team). One place, so the screens never
/// decide it themselves (docs/CHAT-MOBILE-SCREENS.md §A).
class StartService {
  final _session = locator<SessionService>();
  final _config = locator<ConfigService>();
  final _live = locator<LiveService>();
  final _nav = locator<NavigationService>();
  final _log = locator<LoggerService>();

  /// A1: sign-in from the phone, configuration, stream, then the first screen.
  /// Without the server and without a kept configuration: A2n (offline) or A2 (server problem).
  Future<void> start() async {
    _session.onEndedByServer = _endedByServer;
    final haveKept = _config.useKept();
    await _session.restore();
    if (haveKept) {
      // the configuration is already on the phone: open at once, refresh it in the background (no waiting for the server)
      unawaited(_refreshConfig());
    } else {
      try {
        await _config.load();
      } catch (e, s) {
        _log.error('start: no configuration', e, s);
        await _nav.clearStackAndShow(Routes.chatUnavailableView, arguments: ChatUnavailableViewArguments(offline: e is OcError && e.offline));
        return;
      }
    }
    // J12: older than the server allows → update first
    if (await _tooOld()) return;
    locator<ChatService>().attach();   // the list kept on the phone shows until `hello`
    if (_session.signedIn) {
      locator<StoryService>().attach();
      locator<CallService>().attach();   // calls: the history kept on the phone, then the server's
      unawaited(locator<PushService>().attach());   // notifications, and ringing when the app is closed
    }   // stories: the feed kept on the phone, then the server's
    locator<SecurityService>().attach();   // codes asked for this account elsewhere; signed out when replaced
    locator<DeepLinkService>().start();   // the sign-in link of the code email
    // the live stream is for signed-in members only (no guests in the app); on a break it stays closed (I7)
    if (_session.signedIn && !locator<BreakService>().on) _live.start();
    if (_session.signedIn) return home();
    await _nav.clearStackAndShow(Routes.welcomeView);
  }

  /// J12: the version this app needs is higher than mine → the update screen (true)
  Future<bool> _tooOld() async {
    final min = _config.config?.app?.minVersion;
    if (min == null || min.isEmpty) return false;
    final mine = await appVersion();
    if (compareVersions(mine, min) >= 0) return false;
    await _nav.clearStackAndShow(Routes.updateRequiredView, arguments: UpdateRequiredViewArguments(current: mine));
    return true;
  }

  /// the fresh configuration, after the first screen is open: new texts show as they come; a newer minimum version
  /// sends the app to the update screen
  Future<void> _refreshConfig() async {
    try {
      await _config.load();
    } catch (e, s) {
      _log.error('start: configuration not refreshed', e, s);
      return;
    }
    await _tooOld();
  }

  /// this app's version ("1.0.0"); tests replace it
  static Future<String> Function() appVersion = () async => (await PackageInfo.fromPlatform()).version;

  /// after signing in (code, two-step, new account, team): the stream with the new token, then home
  Future<void> signedIn() async {
    _live.start();
    locator<StoryService>().attach();
    locator<CallService>().attach();
    unawaited(locator<PushService>().attach());
    await home();
  }

  /// signed out: forget this account's chats, close the stream (the app has no guests), back to the start
  Future<void> signedOut() async {
    await locator<PushService>().off();   // this phone stops getting the account's notifications and calls
    _live.stop();
    await locator<ChatService>().signedOut();
    locator<StoryService>().reset();
    locator<CallService>().reset();
    await locator<BreakService>().clear();   // a break belongs to the account
    locator<SecurityService>().forget();
    await _nav.clearStackAndShow(Routes.welcomeView);
  }

  /// the server ended the sign-in (expired / revoked token): say so, back to the start screens
  Future<void> _endedByServer() async {
    locator<ToastService>().show(_config.t('auth.signedOut'), kind: OcToastKind.info);
    await signedOut();
  }

  /// home: the chat list (B1)
  Future<void> home() async => _nav.clearStackAndShow(Routes.chatListView);
}
