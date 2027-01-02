import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'requests_viewmodel.dart';

/// D3 Chat requests: Received · Sent.
class RequestsView extends StackedView<RequestsViewModel> {
  const RequestsView({super.key, this.sent = false});

  final bool sent;

  @override
  Widget builder(BuildContext context, RequestsViewModel m, Widget? child) {
    final p = context.oc;
    final list = m.sentTab ? m.sent : m.received;
    final invites = m.sentTab ? const <ApiGroup>[] : m.invites;
    const waits = SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2));
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('people.requests'),
      children: [
        OcInset(OcSegmented(
          items: [for (final (name, n) in [(m.t('app.received'), m.received.length + m.invites.length), (m.t('app.sent'), m.sent.length)]) n == 0 ? name : '$name $n'],
          selected: m.sentTab ? 1 : 0,
          onSelect: (i) => m.showSent(i == 1),
        )),
        if (invites.isNotEmpty)
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (final (i, g) in invites.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                  OcListRow(
                    key: Key('invite-${g.id}'),
                    leading: OcAvatar(name: g.name, gradient: g.gradient, photo: m.groupPhoto(g), size: 44),
                    title: g.name,
                    subtitle: m.invitedBy(g),
                    subtitleLines: 2,
                    onTap: () => m.openGroup(g),
                  ),
                  // (under it: a group's name and who invites need the whole line)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(72, 0, OcSpace.l, OcSpace.m),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: m.busyWith == g.id
                          ? waits
                          : Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, children: [
                              OcChip(key: Key('invite-yes-${g.id}'), label: m.groupJoin(g), selected: true, onTap: () => m.join(g)),
                              OcChip(key: Key('invite-no-${g.id}'), label: m.t('groups.decline'), onTap: () => m.refuse(g)),
                            ]),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        if (list.isEmpty && invites.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: OcSpace.xxl),
            child: OcEmptyState(icon: m.sentTab ? Icons.outbox_outlined : Icons.inbox_outlined, title: m.sentTab ? m.t('app.noSent') : m.t('app.noReceived'), text: m.t(m.sentTab ? 'app.sentHow' : 'app.receivedHow')),
          )
        else if (list.isNotEmpty)
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 72, color: p.line),
                  OcListRow(
                    leading: OcAvatar(name: m.name(list[i].uid), gradient: m.gradient(list[i].uid), photo: m.photo(list[i].uid), size: 44),
                    title: m.name(list[i].uid),
                    subtitle: m.sentTab ? m.sentOn(list[i]) : m.note(list[i]),
                    onTap: () => m.open(list[i].uid),
                    trailing: m.busyWith == list[i].uid
                        ? waits
                        : m.sentTab
                            ? OcChip(label: m.t('pm.cancel'), onTap: () => m.withdraw(list[i]))
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                OcChip(label: m.t('pm.accept'), selected: true, onTap: () => m.accept(list[i])),
                                const SizedBox(width: 6),
                                OcIconButton(icon: Icons.close_rounded, label: m.t('pm.decline'), size: 36, onTap: () => m.decline(list[i])),
                              ]),
                  ),
                ],
              ]),
            ),
          ),
        if (!m.sentTab && m.received.isNotEmpty) OcInset(Text(m.t('app.requestsNote'), style: OcType.meta.copyWith(color: p.inkSoft))),
      ],
    );
  }

  @override
  void onViewModelReady(RequestsViewModel viewModel) => viewModel.opened();

  @override
  RequestsViewModel viewModelBuilder(BuildContext context) => RequestsViewModel(sentTab: sent);
}
