import 'package:flutter/material.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// Asks for a short name (a new folder, a rename): a centered dialog, no sheet.
/// `_dialogs.showCustomDialog(variant: DialogType.name, title: …, description: (the current name),
/// mainButtonTitle: …, secondaryButtonTitle: …)`; `response?.data` is the name (trimmed), null when cancelled.
class NameDialog extends StatefulWidget {
  const NameDialog({super.key, required this.request, required this.completer});

  final DialogRequest request;
  final Function(DialogResponse) completer;

  static const maxLength = 24;

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  late final _text = TextEditingController(text: widget.request.description ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final v = _text.text.trim();
    if (v.isNotEmpty) widget.completer(DialogResponse(confirmed: true, data: v));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: OcShapes.sheetRadius,
        padding: const EdgeInsets.fromLTRB(OcSpace.xxl, OcSpace.xxl, OcSpace.xxl, OcSpace.l),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.request.title != null) Text(widget.request.title!, style: OcType.heading.copyWith(fontSize: 20, color: p.ink)),
          const SizedBox(height: OcSpace.l),
          OcTextField(key: const Key('name-field'), controller: _text, maxLength: NameDialog.maxLength, autofocus: true, onSubmitted: (_) => _save(), onChanged: (_) => setState(() {})),
          const SizedBox(height: OcSpace.l),
          OcButton(key: const Key('name-save'), label: widget.request.mainButtonTitle ?? 'OK', expand: true, onTap: _text.text.trim().isEmpty ? null : _save),
          OcButton(label: widget.request.secondaryButtonTitle ?? 'Cancel', kind: OcButtonKind.plain, expand: true, onTap: () => widget.completer(DialogResponse(confirmed: false))),
        ]),
      ),
    );
  }
}
