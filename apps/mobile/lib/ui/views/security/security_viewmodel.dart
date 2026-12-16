import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/security_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// J10 Security: the two-step password (on / off, change, a pending removal to stop), the phone the account is
/// signed in on and the earlier devices, then blocked people and delete account. One device per account, so
/// there is no list of sessions to end (docs/CHAT-MOBILE-API.md §8.11).
class SecurityViewModel extends ReactiveViewModel with OcTexts {
  final security = locator<SecurityService>();
  final _chat = locator<ChatService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [security, _chat];

  /// the error of the last load (null: none)
  String? loadError;

  bool get loaded => security.state != null;
  bool get twoStep => security.state?.twoStep ?? false;

  String get twoStepValue => t(twoStep ? 'app.security.on' : 'app.security.off');

  String? get hint {
    final h = security.state?.hint;
    return twoStep && h != null && h.isNotEmpty ? t('auth.twoStepHint', {'hint': h}) : null;
  }

  /// "Your two-step password will be removed on …" (someone said they forgot it)
  String? get resetNotice {
    final at = security.resetAt;
    return at == null ? null : t('app.security.resetPending', {'date': OcFormat.dateTime(at)});
  }

  ApiDevice? get current => security.devices?.current;
  List<ApiDevice> get earlier => security.devices?.history ?? const [];

  int get blocked => _chat.blockedPeople.length;

  Future<void> load() async {
    loadError = null;
    try {
      await runBusyFuture(security.load(), throwException: true);
    } on OcError catch (e) {
      loadError = e.offline ? t('chat.offline') : (e.message ?? t('auth.err.generic'));
    } catch (_) {
      loadError = t('auth.err.generic');
    }
    if (loadError != null) locator<ToastService>().show(loadError!, kind: OcToastKind.bad);
    rebuildUi();
  }

  String _when(int? ms) => ms == null ? '' : OcFormat.dateTime(DateTime.fromMillisecondsSinceEpoch(ms));

  /// "iPhone · app 1.0.0"
  String deviceTitle(ApiDevice d) => d.app == null || d.app!.isEmpty ? d.name : '${d.name} · ${d.app}';

  /// the current one: "This phone · since …"; an earlier one: how it ended, and when
  String deviceLine(ApiDevice d, {bool here = false}) {
    if (here) return t('app.security.thisPhone', {'date': _when(d.signedInAt)});
    final key = switch (d.endReason) {
      ApiDeviceEndReason.replaced => 'app.security.endReplaced',
      ApiDeviceEndReason.team => 'app.security.endTeam',
      _ => 'app.security.endSignout',
    };
    return t(key, {'date': _when(d.signedOutAt ?? d.lastSeenAt ?? d.signedInAt)});
  }

  bool isPhone(ApiDevice d) => d.platform != ApiDevicePlatform.web;

  void twoStepScreen() => _nav.navigateToTwoStepView();

  Future<void> stopReset() async {
    try {
      await security.cancelReset();
      locator<ToastService>().show(t('app.security.resetStopped'), kind: OcToastKind.ok);
    } on OcError catch (e) {
      locator<ToastService>().show(e.offline ? t('chat.offline') : (e.message ?? t('auth.err.generic')), kind: OcToastKind.bad);
    }
  }

  void blockedScreen() => _nav.navigateToBlockedView();
  void deleteAccount() => _nav.navigateToDeleteAccountView();
}
