import 'package:flutter/widgets.dart';
import 'package:stacked_services/stacked_services.dart';

import '../ui/widgets/common/oc_message_menu.dart';

/// Opens the app's one pop-up menu from a view model (no bottom sheets: the owner's choice, as in the usual chat
/// apps). The picked action's id comes back; null when closed. Tests replace it with their own answers.
class MenuService {
  Future<String?> show({
    String? title,
    String? description,
    Widget? preview,
    OcMenuAlign align = OcMenuAlign.center,
    required List<OcMenuAction> actions,
    String closeLabel = 'Close',
  }) async {
    final context = StackedService.navigatorKey?.currentContext;
    if (context == null || actions.isEmpty) return null;
    return showOcMenu(context, title: title, description: description, preview: preview, align: align, actions: actions, closeLabel: closeLabel);
  }
}
