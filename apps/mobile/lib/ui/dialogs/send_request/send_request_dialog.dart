import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'send_request_dialog_model.dart';

/// D2 Send a chat request, as a dialog in the middle (no bottom sheets): the person, a note, Send request.
/// `_dialogs.showCustomDialog(variant: DialogType.sendRequest, title: …, data: uid)`; `response?.confirmed`.
class SendRequestDialog extends StatelessWidget {
  const SendRequestDialog({super.key, required this.request, required this.completer});

  final DialogRequest request;
  final Function(DialogResponse) completer;

  @override
  Widget build(BuildContext context) => ViewModelBuilder<SendRequestDialogModel>.reactive(
        viewModelBuilder: () => SendRequestDialogModel(uid: request.data as String, done: () => completer(DialogResponse(confirmed: true))),
        builder: (context, m, _) {
          final p = context.oc;
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: OcSurface(
                kind: OcSurfaceKind.card,
                radius: OcShapes.sheetRadius,
                padding: const EdgeInsets.fromLTRB(OcSpace.xl, OcSpace.xl, OcSpace.xl, OcSpace.m),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Semantics(header: true, child: Text(request.title ?? '', style: OcType.heading.copyWith(fontSize: 20, color: p.ink))),
                  const SizedBox(height: OcSpace.m),
                  Row(children: [
                    OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 44),
                    const SizedBox(width: OcSpace.m),
                    Expanded(child: Text(m.name, style: OcType.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: p.ink))),
                  ]),
                  const SizedBox(height: OcSpace.m),
                  if (m.notice != null) ...[OcNotice(text: m.notice!), const SizedBox(height: OcSpace.m)],
                  OcTextField(
                    controller: m.field('note'),
                    label: m.t('pm.noteLabel'),
                    hint: m.t('pm.notePlaceholder'),
                    help: m.t('app.noteHelp', {'name': m.name}),
                    error: m.errors['note'],
                    maxLines: 4,
                    maxLength: SendRequestDialogModel.noteMax,
                  ),
                  const SizedBox(height: OcSpace.l),
                  OcButton(label: m.t('pm.send'), icon: Icons.arrow_upward_rounded, busy: m.isBusy, expand: true, onTap: m.send),
                  OcButton(label: m.t('search.cancel'), kind: OcButtonKind.plain, expand: true, onTap: () => completer(DialogResponse(confirmed: false))),
                ]),
              ),
          );
        },
      );
}
