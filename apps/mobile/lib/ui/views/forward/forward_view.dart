import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/oc_chat_picker.dart';
import '../../widgets/common/widgets.dart';
import 'forward_viewmodel.dart';

/// C10 Forward to, full screen: what is forwarded, search, the chats with a tick, "Send (2)" at the bottom.
class ForwardView extends StackedView<ForwardViewModel> {
  const ForwardView({super.key, required this.messages});

  /// one, or several picked in the chat, in their order
  final List<ApiMessage> messages;

  @override
  Widget builder(BuildContext context, ForwardViewModel m, Widget? child) {
    final p = context.oc;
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
          Expanded(child: Text(m.line, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft))),
        ])),
        OcChatPicker(picks: m, empty: m.t('fwd.noChats')),
      ],
    );
  }

  @override
  ForwardViewModel viewModelBuilder(BuildContext context) => ForwardViewModel(messages: messages);
}
