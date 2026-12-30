import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/poll.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/chat_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// Votes: who chose each answer of a poll, as they come in.
class PollVotesViewModel extends ReactiveViewModel with OcTexts {
  PollVotesViewModel({required this.messageId});

  final String messageId;
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// null: deleted, or it disappeared
  ApiMessage? get message => chat.held(messageId);
  OcPoll? get poll => message == null ? null : OcPoll.of(message!);

  String name(String id) => id == chat.uid ? t('chat.you') : chat.nameOf(id);   // (a name the phone doesn't have yet is asked for)
  String? gradient(String id) => chat.profiles[id]?.gradient;
  String? photo(String id) {
    final u = chat.profiles[id]?.avatarUrl;
    return u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  String count(int n) => n == 1 ? t('poll.vote1') : t('poll.votes', {'n': n});
}

class PollVotesView extends StackedView<PollVotesViewModel> {
  const PollVotesView({super.key, required this.messageId});

  final String messageId;

  @override
  Widget builder(BuildContext context, PollVotesViewModel m, Widget? child) {
    final p = context.oc, poll = m.poll, quiet = OcType.body.copyWith(color: p.inkSoft);
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('poll.results'),
      children: [
        if (poll == null)
          OcInset(Text(m.t('poll.err.gone'), style: quiet))
        else ...[
          OcInset(Text(m.message!.text, style: OcType.heading.copyWith(color: p.ink))),
          for (final (i, option) in poll.options.indexed) ...[
            OcSectionTitle(option, action: Padding(padding: const EdgeInsets.only(left: OcSpace.s), child: Text(m.count(poll.voters[i].length), style: OcType.meta.copyWith(color: p.inkSoft)))),
            if (poll.voters[i].isEmpty)
              OcInset(Text(m.t('poll.none'), style: quiet))
            else
              OcInset(
                OcSurface(
                  kind: OcSurfaceKind.card,
                  radius: OcShapes.cardRadius,
                  child: Column(children: [
                    for (final u in poll.voters[i]) OcListRow(key: Key('voter-$i-$u'), leading: OcAvatar(name: m.chat.avatarName(u), gradient: m.gradient(u), photo: m.photo(u), size: 40), title: m.name(u)),
                  ]),
                ),
                margin: OcSpace.l,
              ),
          ],
        ],
      ],
    );
  }

  @override
  PollVotesViewModel viewModelBuilder(BuildContext context) => PollVotesViewModel(messageId: messageId);
}
