import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../services/security_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// J10b Two-step password: turn it on (password twice, optional hint), change it or turn it off (both need the
/// current one). Asked after the code when signing in on a new phone.
class TwoStepViewModel extends OcFormModel {
  final _security = locator<SecurityService>();

  bool get on => _security.state?.twoStep ?? false;

  @override
  Map<String, List<String>> get serverErrors => const {
        'current': ['auth.err.twoStep', 'auth.err.pwLocked'],
        'password': ['auth.err.password'],
        'hint': ['auth.err.hint'],
      };

  @override
  bool check() {
    final pw = value('password');
    var ok = true;
    if (on) ok &= keep('current', value('current').isEmpty ? 'app.twoStep.err.current' : null);
    ok &= keep('password', pw.length < 8 ? 'auth.err.password' : null);
    ok &= keep('repeat', value('repeat') != pw ? 'app.twoStep.err.repeat' : null);
    final h = value('hint').trim().toLowerCase();
    ok &= keep('hint', h.isNotEmpty && pw.isNotEmpty && h.contains(pw.toLowerCase()) ? 'auth.err.hint' : null);
    return ok;
  }

  Future<void> save() async {
    final was = on;
    if (!await submit(() => _security.setTwoStep(password: value('password'), hint: value('hint'), current: was ? value('current') : null))) return;
    _done(t(was ? 'app.twoStep.changed' : 'app.twoStep.saved'));
  }

  /// with the current password, after a confirmation
  Future<void> turnOff() async {
    errors.clear();
    notice = null;
    if (!keep('current', value('current').isEmpty ? 'app.twoStep.err.current' : null)) return rebuildUi();
    final r = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: t('app.twoStep.offConfirm'),
      description: t('app.twoStep.offText'),
      mainButtonTitle: t('app.twoStep.off'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (r?.confirmed != true) return;
    if (!await submit(() => _security.twoStepOff(value('current')), checks: false)) return;
    _done(t('app.twoStep.turnedOff'));
  }

  void _done(String text) {
    for (final f in ['current', 'password', 'repeat', 'hint']) {
      field(f).clear();
    }
    locator<ToastService>().show(text, kind: OcToastKind.ok);
    locator<NavigationService>().back();
  }
}
