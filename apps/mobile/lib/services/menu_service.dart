import 'package:flutter/widgets.dart';
import 'package:stacked_services/stacked_services.dart';

import '../ui/widgets/common/oc_message_menu.dart';

/// Opens the app's one menu from a view model: a bottom sheet, or the lifted preview when one is given (see
/// [showOcMenu]). The picked action's id comes back; null when closed. Tests replace it with their own answers.
class MenuService {
  Future<String?> show({
    String? title,
    String? description,
    Widget? preview,
    OcMenuAlign align = OcMenuAlign.center,
    required List<OcMenuAction> actions,
    String closeLabel = 'Close',

    /// tiles instead of rows (see [showOcMenu])
    bool grid = false,

    /// where the row the [preview] shows is (see [showOcMenu]): it lifts out of it
    Rect? from,
  }) async {
    final context = StackedService.navigatorKey?.currentContext;
    if (context == null || actions.isEmpty) return null;
    return showOcMenu(context, title: title, description: description, preview: preview, align: align, actions: actions, closeLabel: closeLabel, grid: grid, from: from, stays: true);
  }
}
