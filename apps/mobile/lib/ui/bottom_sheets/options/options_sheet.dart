import 'package:flutter/material.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// One choice of the options sheet.
class OcOption {
  const OcOption({required this.id, required this.label, this.icon, this.danger = false});

  final String id;
  final String label;
  final IconData? icon;
  final bool danger;
}

/// The options sheet (long-press menus, "…" buttons). Opened by a view model:
/// `_sheets.showCustomSheet(variant: BottomSheetType.options, title: …, data: <OcOption>[…])`;
/// the picked option's id comes back in `response?.data`.
class OptionsSheet extends StatelessWidget {
  const OptionsSheet({super.key, required this.request, required this.completer});

  final SheetRequest request;
  final Function(SheetResponse) completer;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final options = (request.data as List<OcOption>?) ?? const [];
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(OcSpace.s, 0, OcSpace.s, OcSpace.s),
      child: OcSurface(
        kind: OcSurfaceKind.sheet,
        radius: OcShapes.sheetRadius,
        padding: const EdgeInsets.only(top: 10, bottom: OcSpace.s),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: p.line, borderRadius: OcShapes.r(3)))),
          if (request.title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.l, OcSpace.screen, OcSpace.xs),
              child: Text(request.title!, style: OcType.heading.copyWith(color: p.ink)),
            ),
          if (request.description != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
              child: Text(request.description!, style: OcType.meta.copyWith(color: p.inkSoft)),
            ),
          const SizedBox(height: OcSpace.s),
          for (final o in options)
            OcListRow(
              title: o.label,
              danger: o.danger,
              leading: o.icon == null ? null : Icon(o.icon, size: 22, color: o.danger ? p.bad : p.ink),
              onTap: () => completer(SheetResponse(confirmed: true, data: o.id)),
            ),
        ]),
      ),
    );
  }
}
