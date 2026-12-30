import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../utils/format.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'message_info_viewmodel.dart';

/// C14 Message info: my message, "Read by N", "Delivered to N".
class MessageInfoView extends StackedView<MessageInfoViewModel> {
  const MessageInfoView({super.key, required this.roomId, required this.messageId});

  final String roomId;
  final String messageId;

  @override
  Widget builder(BuildContext context, MessageInfoViewModel m, Widget? child) {
    final p = context.oc;
    final msg = m.message;
    Widget list(String title, List<({String who, int? read, int? delivered})> people, {required bool read}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcSectionTitle(title),
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: Column(children: [
                for (final x in people)
                  OcListRow(
                    leading: OcAvatar(name: m.name(x.who), gradient: m.gradient(x.who), photo: m.photo(x.who), size: 40),
                    title: m.name(x.who),
                    subtitle: read ? m.t('app.readAt', {'time': m.at(x.read!)}) : m.t('app.deliveredAt', {'time': m.at(x.delivered!)}),
                  ),
              ]),
            ),
            margin: OcSpace.l,
          ),
        ]);
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.info'),
      children: [
        if (msg != null) OcInset(OcBubble(mine: true, text: msg.text.isEmpty ? m.chat.messagePreview(msg) : msg.text, time: OcFormat.timeMs(m.chat.timeOf(msg)), tick: m.tick)),
        if (m.readers.isNotEmpty) list(m.t('app.readBy', {'n': m.readers.length}), m.readers, read: true),
        if (m.deliveredOnly.isNotEmpty) list(m.t('app.deliveredTo', {'n': m.deliveredOnly.length}), m.deliveredOnly, read: false),
        if (m.people.isEmpty) OcInset(Text(m.t('app.notDelivered'), style: OcType.body.copyWith(color: p.inkSoft))),
      ],
    );
  }

  @override
  MessageInfoViewModel viewModelBuilder(BuildContext context) => MessageInfoViewModel(roomId: roomId, messageId: messageId);
}
