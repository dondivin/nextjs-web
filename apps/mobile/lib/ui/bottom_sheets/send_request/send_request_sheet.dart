import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'send_request_sheet_model.dart';

/// D2 Send a chat request: the person, a note, Send request.
class SendRequestSheet extends StatelessWidget {
  const SendRequestSheet({super.key, required this.request, required this.completer});

  final SheetRequest request;
  final Function(SheetResponse) completer;

  @override
  Widget build(BuildContext context) => ViewModelBuilder<SendRequestSheetModel>.reactive(
        viewModelBuilder: () => SendRequestSheetModel(uid: request.data as String, done: () => completer(SheetResponse(confirmed: true))),
        builder: (context, m, _) {
          final p = context.oc;
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(OcSpace.s, 0, OcSpace.s, OcSpace.s),
              child: OcSurface(
                kind: OcSurfaceKind.card,
                radius: OcShapes.sheetRadius,
                padding: const EdgeInsets.fromLTRB(OcSpace.screen, 10, OcSpace.screen, OcSpace.l),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: p.line, borderRadius: OcShapes.r(3)))),
                  const SizedBox(height: OcSpace.l),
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
                    maxLength: SendRequestSheetModel.noteMax,
                  ),
                  const SizedBox(height: OcSpace.l),
                  OcButton(label: m.t('pm.send'), icon: Icons.arrow_upward_rounded, busy: m.isBusy, expand: true, onTap: m.send),
                ]),
              ),
            ),
          );
        },
      );
}
