import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/devices_service.dart';
import '../../../services/security_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// J10 Security: the two-step password (on / off, change, a pending removal to stop), the phone the account is
/// signed in on, my other devices (approve or sign out, from the main phone) and the earlier ones, then blocked people
/// and delete account (docs/CHAT-MOBILE-API.md §8.11).
class SecurityViewModel extends ReactiveViewModel with OcTexts {
  final security = locator<SecurityService>();
  final devices = locator<DevicesService>();
  final _chat = locator<ChatService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [security, devices, _chat];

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

  /// this device is linked to the main phone (which looks after the devices)
  bool get linked => devices.linked;
  List<ApiOtherDevice> get others => devices.others;

  String otherTitle(ApiOtherDevice d) => d.app == null || d.app!.isEmpty ? d.name : '${d.name} · ${d.app}';

  String otherLine(ApiOtherDevice d) => d.waiting
      ? t(linked ? 'app.devices.waiting' : 'app.devices.toApprove')
      : t(d.n == 1 ? 'app.devices.mainPhone' : 'app.devices.since', {'date': _when(d.signedInAt)});

  /// one of my other devices: compare its code, or sign it out
  Future<void> other(ApiOtherDevice d) async {
    if (d.waiting) return _nav.navigateToLinkApproveView(id: d.id);
    final r = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: t('app.devices.outTitle', {'device': d.name}),
      description: t('app.devices.outText'),
      mainButtonTitle: t('auth.signOut'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (r?.confirmed != true) return;
    try {
      await devices.remove(d.id);
    } on OcError catch (e) {
      locator<ToastService>().show(e.offline ? t('chat.offline') : (e.message ?? t('auth.err.generic')), kind: OcToastKind.bad);
    }
  }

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
      ApiDeviceEndReason.removed => 'app.devices.endRemoved',
      ApiDeviceEndReason.main => 'app.devices.endMain',
      _ => 'app.security.endSignout',
    };
    return t(key, {'date': _when(d.signedOutAt ?? d.lastSeenAt ?? d.signedInAt)});
  }

  bool isPhone(ApiDevice d) => d.platform != ApiDevicePlatform.web;

  /// by the name the app gave when signing in (DeviceService)
  bool isTablet(String name) => name == 'iPad' || name.contains('tablet');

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
