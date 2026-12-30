import 'package:flutter/material.dart';

import '../../../app/app.locator.dart';
import '../../../services/api_service.dart';
import '../../common/oc_chat_picks.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'widgets.dart';

/// Search and my chats with a tick (Forward to, Send to). [empty]: said when there is no chat to pick.
class OcChatPicker extends StatelessWidget {
  const OcChatPicker({super.key, required this.picks, required this.empty});

  final OcChatPicks picks;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, m = picks, rooms = m.rooms;
    String? photo(String? u) => u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OcInset(OcSearchField(controller: m.search, hint: m.t('fwd.search'), onChanged: (_) => m.rebuildUi(), clearLabel: m.t('app.search.clear'))),
      const SizedBox(height: OcSpace.s),
      if (rooms.isEmpty)
        OcInset(Padding(padding: const EdgeInsets.all(OcSpace.xl), child: Text(empty, textAlign: TextAlign.center, style: OcType.body.copyWith(color: p.inkSoft))))
      else
        for (final r in rooms)
          Semantics(
            checked: m.picked.contains(r.id),
            child: OcListRow(
              key: Key('pick-${r.id}'),
              leading: OcAvatar(
                name: r.title,
                gradient: r.group?.gradient ?? (r.isPerson ? m.chat.profiles[r.uid]?.gradient : null),
                photo: photo(r.group?.photo ?? (r.isPerson ? m.chat.profiles[r.uid]?.avatarUrl : null)),
                online: r.isPerson && m.chat.isOnline(r.uid),
                size: 44,
              ),
              title: r.title,
              trailing: OcMark(m.picked.contains(r.id)),
              onTap: () => m.toggle(r.id),
            ),
          ),
    ]);
  }
}
