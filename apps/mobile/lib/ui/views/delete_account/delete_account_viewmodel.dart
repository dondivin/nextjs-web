import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// J5 Delete account: what goes, a break instead, type DELETE, then gone (back to the start).
class DeleteAccountViewModel extends BaseViewModel with OcTexts {
  final confirm = TextEditingController();

  /// the word to type, the same in every language (the server checks it too)
  static const word = 'DELETE';

  bool get ready => confirm.text.trim().toUpperCase() == word;

  void typed(String _) => rebuildUi();

  void takeBreak() => locator<NavigationService>().replaceWithTakeBreakView();

  Future<void> delete() async {
    if (!ready || isBusy) return;
    try {
      await runBusyFuture(locator<SessionService>().deleteAccount(), throwException: true);
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
      return;
    }
    locator<ToastService>().show(t('app.accountDeleted'), kind: OcToastKind.ok);
    await locator<StartService>().signedOut();
  }

  @override
  void dispose() {
    confirm.dispose();
    super.dispose();
  }
}
