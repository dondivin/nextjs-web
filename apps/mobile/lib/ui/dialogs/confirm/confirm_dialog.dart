import 'package:flutter/material.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// "Are you sure?": the one confirm dialog (leave a room, block, delete). Opened by a view model:
/// `_dialogs.showCustomDialog(variant: DialogType.confirm, title: …, description: …, mainButtonTitle: …,
/// secondaryButtonTitle: …, data: true /* a destructive action: red button */)`; `response?.confirmed`.
class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({super.key, required this.request, required this.completer});

  final DialogRequest request;
  final Function(DialogResponse) completer;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final danger = request.data == true;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: OcShapes.sheetRadius,
        padding: const EdgeInsets.fromLTRB(OcSpace.xxl, OcSpace.xxl, OcSpace.xxl, OcSpace.l),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (request.title != null) Text(request.title!, style: OcType.heading.copyWith(fontSize: 20, color: p.ink)),
          if (request.description != null) ...[
            const SizedBox(height: OcSpace.s),
            Text(request.description!, style: OcType.message.copyWith(color: p.inkSoft)),
          ],
          const SizedBox(height: OcSpace.xl),
          OcButton(
            label: request.mainButtonTitle ?? 'OK',
            kind: danger ? OcButtonKind.danger : OcButtonKind.main,
            expand: true,
            onTap: () => completer(DialogResponse(confirmed: true)),
          ),
          if (request.secondaryButtonTitle != null)
            OcButton(label: request.secondaryButtonTitle!, kind: OcButtonKind.plain, expand: true, onTap: () => completer(DialogResponse(confirmed: false))),
        ]),
      ),
    );
  }
}
