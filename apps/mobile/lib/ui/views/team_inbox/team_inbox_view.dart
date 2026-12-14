import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';

/// H1 Team inbox: every member's help chat, newest first; Waiting = the member wrote last.
class TeamInboxViewModel extends ReactiveViewModel with OcTexts {
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  bool waitingOnly = true;
  void show(bool waiting) {
    waitingOnly = waiting;
    rebuildUi();
  }

  List<OcRoomRow> get rows {
    final waiting = chat.waitingThreads.toSet();
    return chat.rows(OcRoomFilter.all).where((r) => r.room.kind == OcRoomKind.sup && (!waitingOnly || waiting.contains(r.room.uid))).toList();
  }

  String? photo(String uid) {
    final u = chat.profiles[uid]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  void open(OcRoom r) => locator<NavigationService>().navigateToConversationView(roomId: r.id);
}

class TeamInboxView extends StackedView<TeamInboxViewModel> {
  const TeamInboxView({super.key});

  @override
  Widget builder(BuildContext context, TeamInboxViewModel m, Widget? child) {
    final rows = m.rows;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.teamInbox'),
      gap: OcSpace.s,
      children: [
        OcInset(OcSegmented(
          items: ['${m.t('app.waitingTab')} ${m.chat.waitingThreads.length}', '${m.t('chat.filter.all')} ${m.chat.threads.length}'],
          selected: m.waitingOnly ? 0 : 1,
          onSelect: (i) => m.show(i == 0),
        )),
        if (rows.isEmpty)
          Padding(padding: const EdgeInsets.only(top: OcSpace.xl), child: OcEmptyState(icon: Icons.inbox_outlined, title: m.t('app.noThreads')))
        else
          for (final r in rows)
            OcChatRow(
              avatar: OcAvatar(name: r.room.title, gradient: m.chat.profiles[r.room.uid]?.gradient, photo: m.photo(r.room.uid!), online: r.online),
              title: r.room.title,
              preview: r.preview,
              time: m.chat.listTime(r.ts),
              unread: r.unread,
              ticks: r.tick,
              onTap: () => m.open(r.room),
            ),
      ],
    );
  }

  @override
  TeamInboxViewModel viewModelBuilder(BuildContext context) => TeamInboxViewModel();
}
