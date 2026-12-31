import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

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
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('people.requests'),
      children: [
        OcInset(OcSegmented(
          items: [for (final (name, n) in [(m.t('app.received'), m.received.length), (m.t('app.sent'), m.sent.length)]) n == 0 ? name : '$name $n'],
          selected: m.sentTab ? 1 : 0,
          onSelect: (i) => m.showSent(i == 1),
        )),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: OcSpace.xxl),
            child: OcEmptyState(icon: m.sentTab ? Icons.outbox_outlined : Icons.inbox_outlined, title: m.sentTab ? m.t('app.noSent') : m.t('app.noReceived'), text: m.t(m.sentTab ? 'app.sentHow' : 'app.receivedHow')),
          )
        else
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
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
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
  RequestsViewModel viewModelBuilder(BuildContext context) => RequestsViewModel(sentTab: sent);
}
