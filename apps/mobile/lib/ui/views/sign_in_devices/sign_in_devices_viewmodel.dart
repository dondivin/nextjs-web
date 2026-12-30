import '../../../app/app.locator.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// The last step of signing in while my main phone is signed in: use TalkBie on both, or only on this device.
class SignInDevicesViewModel extends OcFormModel {
  final _session = locator<SessionService>();

  /// the main phone's name; kept: the sign-in is over once it's answered
  late final String main = _session.flow?.main ?? '';
  late final bool bothOk = _session.flow?.bothOk ?? false;
  late final int max = _session.flow?.max ?? 0;

  /// which answer is on its way (null: none)
  bool? choosing;

  @override
  bool check() => true;

  Future<void> choose(bool both) async {
    if (choosing != null) return;
    choosing = both;
    rebuildUi();
    final ok = await submit(() => _session.useBoth(both), checks: false);
    if (!ok) {
      choosing = null;
      rebuildUi();
      return;
    }
    if (!both) locator<ToastService>().show(t('auth.welcome', {'name': _session.name ?? ''}), kind: OcToastKind.ok);
    await locator<StartService>().signedIn();
  }
}
