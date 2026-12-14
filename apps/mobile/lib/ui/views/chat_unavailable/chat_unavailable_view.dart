import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'chat_unavailable_viewmodel.dart';

/// A2 Chat unavailable · A2n no network: one screen, two states.
/// Before the first configuration there are no server texts: these screens then show English (the only words the
/// app carries itself).
class ChatUnavailableView extends StackedView<ChatUnavailableViewModel> {
  const ChatUnavailableView({super.key, required this.offline});

  final bool offline;

  @override
  Widget builder(BuildContext context, ChatUnavailableViewModel m, Widget? child) {
    String text(String key, String english) {
      final v = m.t(key);
      return v == key ? english : v;
    }

    return OcPage(
      top: 96,
      gap: OcSpace.l,
      children: [
        Center(child: OcStatusIcon(icon: offline ? Icons.wifi_off_rounded : Icons.schedule_rounded)),
        OcScreenTitle(
          center: true,
          title: offline ? text('app.offlineTitle', 'You’re offline') : text('app.unavailableTitle', 'The chat is taking a short break'),
          intro: offline ? text('app.offlineBody', 'Check your Wi-Fi or mobile data, then try again.') : text('chat.gate.unavailable', 'The live chat is not available right now. Check back soon.'),
        ),
        Center(child: OcButton(label: text('mp.retry', 'Try again'), busy: m.isBusy, onTap: m.retry)),
      ],
    );
  }

  @override
  ChatUnavailableViewModel viewModelBuilder(BuildContext context) => ChatUnavailableViewModel(offline: offline);
}
