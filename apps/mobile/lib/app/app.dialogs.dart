// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// StackedDialogGenerator
// **************************************************************************

import 'package:stacked_services/stacked_services.dart';

import 'app.locator.dart';
import '../ui/dialogs/confirm/confirm_dialog.dart';
import '../ui/dialogs/name/name_dialog.dart';
import '../ui/dialogs/send_request/send_request_dialog.dart';

enum DialogType { confirm, sendRequest, name }

void setupDialogUi() {
  final dialogService = locator<DialogService>();

  final Map<DialogType, DialogBuilder> builders = {
    DialogType.confirm: (context, request, completer) =>
        ConfirmDialog(request: request, completer: completer),
    DialogType.sendRequest: (context, request, completer) =>
        SendRequestDialog(request: request, completer: completer),
    DialogType.name: (context, request, completer) =>
        NameDialog(request: request, completer: completer),
  };

  dialogService.registerCustomDialogBuilders(builders);
}
