import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'forward_viewmodel.dart';

/// C10 Forward to, full screen: what is forwarded, search, the chats with a tick, "Send (2)" at the bottom.
class ForwardView extends StackedView<ForwardViewModel> {
  const ForwardView({super.key, required this.message});

  final ApiMessage message;

  @override
  Widget builder(BuildContext context, ForwardViewModel m, Widget? child) {
    final p = context.oc;
    final rooms = m.rooms;
    String? photo(String? u) => u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('fwd.title'),
      gap: OcSpace.s,
      actions: [OcButton(key: const Key('forward-send'), label: m.sendLabel, icon: Icons.shortcut_rounded, busy: m.isBusy, expand: true, onTap: m.picked.isEmpty ? null : m.send)],
      children: [
        OcInset(Row(children: [
          Icon(Icons.shortcut_rounded, size: 18, color: p.inkSoft),
          const SizedBox(width: OcSpace.s),
          Expanded(child: Text(m.chat.messagePreview(message), maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft))),
        ])),
        OcInset(OcSearchField(controller: m.search, hint: m.t('fwd.search'), onChanged: (_) => m.rebuildUi(), clearLabel: m.t('app.search.clear'))),
        if (rooms.isEmpty)
          OcInset(Padding(padding: const EdgeInsets.all(OcSpace.xl), child: Text(m.t('fwd.noChats'), textAlign: TextAlign.center, style: OcType.body.copyWith(color: p.inkSoft))))
        else
          Column(children: [
            for (final r in rooms)
              Semantics(
              checked: m.picked.contains(r.id),
              child: OcListRow(
                leading: OcAvatar(
                  name: r.title,
                  gradient: r.group?.gradient ?? (r.isPerson ? m.chat.profiles[r.uid]?.gradient : null),
                  photo: photo(r.group?.photo ?? (r.isPerson ? m.chat.profiles[r.uid]?.avatarUrl : null)),
                  online: r.isPerson && m.chat.isOnline(r.uid),
                  size: 44,
                ),
                title: r.title,
                trailing: Icon(m.picked.contains(r.id) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: m.picked.contains(r.id) ? p.action : p.inkSoft),
                onTap: () => m.toggle(r.id),
              ),
            ),
          ]),
      ],
    );
  }

  @override
  ForwardViewModel viewModelBuilder(BuildContext context) => ForwardViewModel(message: message);
}
