import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'requests_sheet_model.dart';

/// B4 Chat requests: each person, their note, Accept · Decline · Block.
class RequestsSheet extends StatelessWidget {
  const RequestsSheet({super.key, required this.request, required this.completer});

  final SheetRequest request;
  final Function(SheetResponse) completer;

  @override
  Widget build(BuildContext context) => ViewModelBuilder<RequestsSheetModel>.reactive(
        viewModelBuilder: () => RequestsSheetModel(close: () => completer(SheetResponse(confirmed: true))),
        builder: (context, m, _) {
          final p = context.oc;
          return SafeArea(
            minimum: const EdgeInsets.fromLTRB(OcSpace.s, 0, OcSpace.s, OcSpace.s),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
              child: OcSurface(
                kind: OcSurfaceKind.card,
                radius: OcShapes.sheetRadius,
                padding: const EdgeInsets.only(top: 10, bottom: OcSpace.s),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: p.line, borderRadius: OcShapes.r(3)))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.l, OcSpace.screen, OcSpace.s),
                    child: Semantics(header: true, child: Text(request.title ?? '', style: OcType.heading.copyWith(color: p.ink))),
                  ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen, vertical: OcSpace.s),
                      itemCount: m.requests.length,
                      separatorBuilder: (_, _) => Divider(height: OcSpace.xxl, color: p.line),
                      itemBuilder: (_, i) {
                        final r = m.requests[i], busy = m.answering == r.uid;
                        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Row(children: [
                            OcAvatar(name: m.name(r.uid), gradient: m.gradient(r.uid), photo: m.photo(r.uid), size: 44),
                            const SizedBox(width: OcSpace.m),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(m.name(r.uid), style: OcType.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: p.ink)),
                                Text(m.note(r), maxLines: 3, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft)),
                              ]),
                            ),
                          ]),
                          const SizedBox(height: OcSpace.m),
                          Row(children: [
                            Expanded(child: OcButton(label: m.t('pm.accept'), busy: busy, expand: true, onTap: busy ? null : () => m.answer(r, ApiChatRespondInputAction.accept))),
                            const SizedBox(width: OcSpace.s),
                            Expanded(child: OcButton(label: m.t('pm.decline'), kind: OcButtonKind.soft, expand: true, onTap: busy ? null : () => m.answer(r, ApiChatRespondInputAction.decline))),
                          ]),
                          Center(child: OcTextLink(label: m.t('pm.block'), muted: true, onTap: busy ? null : () => m.answer(r, ApiChatRespondInputAction.block))),
                        ]);
                      },
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      );
}
