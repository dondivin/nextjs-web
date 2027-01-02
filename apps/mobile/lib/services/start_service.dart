import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/oc_error.dart';
import '../utils/version.dart';
import 'app_lock_service.dart';
import 'backup_service.dart';
import 'break_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'deep_link_service.dart';
import 'devices_service.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'notice_service.dart';
import 'security_service.dart';
import 'call_service.dart';
import 'push_service.dart';
import 'story_service.dart';
import 'sync_service.dart';
import 'session_service.dart';
import 'share_service.dart';
import 'page_note_service.dart';
import 'picture_service.dart';
import 'translate_service.dart';
import 'voice_text_service.dart';
import 'wallpaper_service.dart';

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
  /// Whatever goes wrong, the app never stays on its first page: A2 then, with Try again. Above all when the phone can't give the
  /// sign-in now (OcSecretsBusy): nobody is signed out for that, and it goes on by itself when the app is opened again.
  Future<void> start() async {
    _again?.dispose();
    _again = null;
    try {
      await _start();
    } catch (e, s) {
      _log.error('start: stopped', e, s);
      _again = AppLifecycleListener(onResume: () => unawaited(start()));
      await _nav.clearStackAndShow(Routes.chatUnavailableView, arguments: const ChatUnavailableViewArguments(offline: false));
    }
  }

  AppLifecycleListener? _again;

  Future<void> _start() async {
    _session.onEndedByServer = _endedByServer;
    final haveKept = _config.useKept();
    await locator<AppLockService>().known();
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
    // signed in, but no chats here yet: the app was removed and installed again (the sign-in outlives it on an iPhone)
    final empty = _session.signedIn && await _noChatsHere();
    locator<ChatService>().attach();   // the list kept on the phone shows until `hello`
    // like WhatsApp: the chats kept on the phone are read before the first screen, so it opens complete (the stream
    // and the server's changes come after, in place). Never more than 2 s.
    if (_session.signedIn) await locator<ChatService>().keptLoaded.timeout(const Duration(seconds: 2), onTimeout: () {});
    if (_session.signedIn) {
      locator<DevicesService>().attach();   // my other devices
      locator<StoryService>().attach();
      locator<CallService>().attach();   // calls: the history kept on the phone, then the server's
      unawaited(locator<BackupService>().attach());   // the daily chat backup
      unawaited(locator<PushService>().attach());   // notifications, and ringing when the app is closed
    }   // stories: the feed kept on the phone, then the server's
    locator<SecurityService>().attach();   // codes asked for this account elsewhere; signed out when replaced
    locator<DeepLinkService>().start();   // the sign-in link of the code email, invite links
    // the live stream is for signed-in members only (no guests in the app); on a break it stays closed (I7)
    if (_session.signedIn && !locator<BreakService>().on) _live.start();
    if (_session.signedIn) {
      if (await locator<DevicesService>().waitsHere()) return _waitForMain();
      if (empty) return _restoreOrHome();
      // like WhatsApp: the pictures of the first screen are drawn with it, not after it. From the phone that takes a
      // moment; the first time they are downloaded, and never waited for longer than this.
      final pictures = locator<PictureService>(), chats = locator<ChatService>();
      await pictures.ready(chats.homePictures(14), within: picturesWait);
      unawaited(pictures.ready(chats.homePictures(60), within: const Duration(minutes: 1)).then((_) => pictures.tidy()));
      return home();
    }
    await locator<AppLockService>().clear();   // (the sign-in ended while the app was closed)
    await _nav.clearStackAndShow(Routes.welcomeView);
  }

  /// the longest the splash stays for the pictures of the first screen
  static const picturesWait = Duration(milliseconds: 1500);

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
    final devices = locator<DevicesService>()..attach();
    if (_session.linkedNow) devices.wait();
    _live.start();
    locator<StoryService>().attach();
    locator<CallService>().attach();
    unawaited(locator<BackupService>().attach());
    unawaited(locator<PushService>().attach());
    if (_session.linkedNow) return _waitForMain();
    await _restoreOrHome();
  }

  /// a linked device opens once the main phone approved it (its chats come from there, not from a backup)
  Future<void> _waitForMain() async => await _nav.clearStackAndShow(Routes.linkWaitingView);

  /// This phone has none of the account's chats yet: a backup on the server is offered first (it can be skipped)
  Future<void> _restoreOrHome() async {
    if (!await locator<BackupService>().found()) return home();
    await _nav.clearStackAndShow(Routes.restoreBackupView, arguments: const RestoreBackupViewArguments(start: true));
  }

  Future<bool> _noChatsHere() async {
    try {
      return await locator<SyncService>().state.owner() == null;
    } catch (e) {
      _log.warn('start: chats kept here not read', e);
      return false;
    }
  }

  /// signed out: forget this account's chats, close the stream (the app has no guests), back to the start
  Future<void> signedOut() async {
    await locator<PushService>().off();   // this phone stops getting the account's notifications and calls
    unawaited(locator<NoticeService>().signedOut());
    locator<ShareService>().signedOut();
    locator<DeepLinkService>().signedOut();
    _live.stop();
    await locator<ChatService>().signedOut();
    locator<BackupService>().reset();
    locator<DevicesService>().reset();
    locator<StoryService>().reset();
    locator<CallService>().reset();
    locator<VoiceTextService>().reset();
    locator<TranslateService>().reset();
    await locator<WallpaperService>().signedOut();
    await locator<PictureService>().signedOut();
    await locator<BreakService>().clear();   // a break belongs to the account
    await locator<AppLockService>().clear();
    locator<SecurityService>().forget();
    await _nav.clearStackAndShow(Routes.welcomeView);
  }

  /// the server ended the sign-in (expired / revoked token): say so, back to the start screens
  Future<void> _endedByServer() async {
    locator<PageNoteService>().say(_config.t('auth.signedOut'), problem: false, leaving: true);
    await signedOut();
  }

  /// home: the chat list (B1)
  Future<void> home() async {
    unawaited(locator<VoiceTextService>().ready());   // (known before a chat opens: "Show text" is there with the message)
    final shown = _nav.clearStackAndShow(Routes.chatListView);
    locator<NoticeService>().home();   // (opened by a tap on a notification: its chat)
    locator<DeepLinkService>().home();   // (an invite link opened the app: its group)
    unawaited(locator<ShareService>().home());   // (something shared from another app: where to send it)
    await shown;
  }
}
