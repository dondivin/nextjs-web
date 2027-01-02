import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/saved_service.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';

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
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
      return;
    }
    await locator<SavedService>().forget();
    await locator<StartService>().signedOut();
  }

  @override
  void dispose() {
    confirm.dispose();
    super.dispose();
  }
}
