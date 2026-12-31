import '../../../app/app.locator.dart';
import '../../../services/session_service.dart';
import '../../common/oc_form_model.dart';

/// The last step of signing in while my main phone is signed in: use TalkBie on both, or only on this device.
class SignInDevicesViewModel extends OcFormModel with OcSignInStep {
  final _session = locator<SessionService>();

  /// the main phone's name; kept: the sign-in is over once it's answered
  late final String main = flow?.main ?? '';
  late final bool bothOk = flow?.bothOk ?? false;
  late final int max = flow?.max ?? 0;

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
    await enter();
  }
}
