import '../../../app/app.locator.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/validators.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A8 New password: the team approved the request kept on this phone; the member picks a password and is signed in.
class NewPasswordViewModel extends OcFormModel {
  final _session = locator<SessionService>();

  String get email => _session.pendingReset?.email ?? '';

  bool get longEnough => OcValidators.password(value('password')) == null;
  bool get same => value('password').isNotEmpty && value('password') == value('again');

  @override
  Map<String, List<String>> get serverErrors => const {'password': ['auth.err.password']};

  @override
  bool check() => keep('password', OcValidators.password(value('password'))) & keep('again', same ? null : 'app.err.noMatch');

  Future<void> save() async {
    String? name;
    final ok = await submit(() async => name = await _session.finishReset(password: value('password')));
    if (!ok) return;
    locator<ToastService>().show(t('auth.reset.done', {'name': name ?? ''}), kind: OcToastKind.ok);
    await locator<StartService>().signedIn();
  }
}
