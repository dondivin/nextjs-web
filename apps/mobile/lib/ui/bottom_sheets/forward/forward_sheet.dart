import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/config_service.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'forward_sheet_model.dart';

/// C10 Forward to: search, the chats with a tick box, "Send (2)".
class ForwardSheet extends StatelessWidget {
  const ForwardSheet({super.key, required this.request, required this.completer});

  final SheetRequest request;
  final Function(SheetResponse) completer;

  @override
  Widget build(BuildContext context) => ViewModelBuilder<ForwardSheetModel>.reactive(
        viewModelBuilder: () => ForwardSheetModel(message: request.data as ApiMessage, done: () => completer(SheetResponse(confirmed: true))),
        builder: (context, m, _) {
          final p = context.oc;
          final rooms = m.rooms;
          String? photo(String? u) => u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(OcSpace.s, 0, OcSpace.s, OcSpace.s),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
                child: OcSurface(
                  kind: OcSurfaceKind.card,
                  radius: OcShapes.sheetRadius,
                  padding: const EdgeInsets.only(top: 10, bottom: OcSpace.m),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: p.line, borderRadius: OcShapes.r(3)))),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.l, OcSpace.screen, OcSpace.m),
                      child: Semantics(header: true, child: Text(ConfigService.plain(request.title ?? ''), style: OcType.heading.copyWith(fontSize: 20, color: p.ink))),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
                      child: OcSearchField(controller: m.search, hint: m.t('fwd.search'), onChanged: (_) => m.rebuildUi(), clearLabel: m.t('app.search.clear')),
                    ),
                    const SizedBox(height: OcSpace.s),
                    Flexible(
                      child: rooms.isEmpty
                          ? Padding(padding: const EdgeInsets.all(OcSpace.xl), child: Text(m.t('fwd.noChats'), textAlign: TextAlign.center, style: OcType.body.copyWith(color: p.inkSoft)))
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: rooms.length,
                              itemBuilder: (_, i) {
                                final r = rooms[i], on = m.picked.contains(r.id);
                                final prof = r.isPerson ? m.chat.profiles[r.uid] : null;
                                return Semantics(
                                  checked: on,
                                  child: OcListRow(
                                    leading: OcAvatar(name: r.title, gradient: r.group?.gradient ?? prof?.gradient, photo: photo(r.group?.photo ?? prof?.avatarUrl), online: r.isPerson && m.chat.isOnline(r.uid), size: 44),
                                    title: r.title,
                                    trailing: Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: on ? p.action : p.inkSoft),
                                    onTap: () => m.toggle(r.id),
                                  ),
                                );
                              },
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.l, 0),
                      child: OcButton(label: m.sendLabel, icon: Icons.shortcut_rounded, busy: m.isBusy, expand: true, onTap: m.picked.isEmpty ? null : m.send),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}
