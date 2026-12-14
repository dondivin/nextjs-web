import 'package:package_info_plus/package_info_plus.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/oc_error.dart';
import '../ui/widgets/common/oc_toast.dart';
import '../services/api/generated/api_models.g.dart';
import '../utils/version.dart';
import 'break_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'session_service.dart';
import 'toast_service.dart';

/// Where the app goes: at start (A1) and after every way of signing in (A4, A5, A8). One place, so the screens never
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
    _config.useKept();
    await _session.restore();
    try {
      await _config.load();
    } catch (e, s) {
      _log.error('start: no configuration', e, s);
      await _nav.clearStackAndShow(Routes.chatUnavailableView, arguments: ChatUnavailableViewArguments(offline: e is OcError && e.offline));
      return;
    }
    // J12: older than the server allows → update first
    final min = _config.config?.app?.minVersion;
    if (min != null && min.isNotEmpty) {
      final mine = await appVersion();
      if (compareVersions(mine, min) < 0) {
        await _nav.clearStackAndShow(Routes.updateRequiredView, arguments: UpdateRequiredViewArguments(current: mine));
        return;
      }
    }
    locator<ChatService>().attach();   // the list kept on the phone shows until `hello`
    // the live stream is for signed-in members only (no guests in the app); on a break it stays closed (I7)
    if (_session.signedIn && !locator<BreakService>().on) _live.start();
    if (_session.signedIn) return home();
    // a password reset asked on this phone comes first (A7 / A8)
    if (_session.pendingReset != null) {
      final st = await _resetStatus();
      if (st == ApiResetStatusResultStatus.approved) {
        await _nav.clearStackAndShow(Routes.welcomeView);
        await _nav.navigateToNewPasswordView();
        return;
      }
      if (st != null && st != ApiResetStatusResultStatus.done) {
        await _nav.clearStackAndShow(Routes.welcomeView);
        await _nav.navigateToResetStatusView();
        return;
      }
    }
    await _nav.clearStackAndShow(Routes.welcomeView);
  }

  /// this app's version ("1.0.0"); tests replace it
  static Future<String> Function() appVersion = () async => (await PackageInfo.fromPlatform()).version;

  /// after signing in / up / a new password: the stream with the new token, then home
  Future<void> signedIn() async {
    _live.start();
    await home();
  }

  /// signed out: forget this account's chats, close the stream (the app has no guests), back to the start
  Future<void> signedOut() async {
    _live.stop();
    await locator<ChatService>().signedOut();
    await locator<BreakService>().clear();   // a break belongs to the account
    await _nav.clearStackAndShow(Routes.welcomeView);
  }

  /// the server ended the sign-in (expired / revoked token): say so, back to the start screens
  Future<void> _endedByServer() async {
    locator<ToastService>().show(_config.t('auth.signedOut'), kind: OcToastKind.info);
    await signedOut();
  }

  /// home: the chat list (B1)
  Future<void> home() async => _nav.clearStackAndShow(Routes.chatListView);

  Future<ApiResetStatusResultStatus?> _resetStatus() async {
    try {
      final st = await _session.resetStatus();
      if (st == ApiResetStatusResultStatus.done) await _session.dropReset();
      return st;
    } catch (e) {
      _log.warn('start: reset status unknown', e);
      return null;
    }
  }
}
