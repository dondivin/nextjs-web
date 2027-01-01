import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/chat_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// Disappearing messages of one chat: after how long its new messages go, for everyone in it. In a group only its
/// admins choose; the others see what is chosen.
class TimerViewModel extends ReactiveViewModel with OcTexts {
  TimerViewModel({required this.room});

  final String room;
  final chat = locator<ChatService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  bool get canChange => chat.canSetTimer(room);

  Future<void> pick(int seconds) async {
    if (isBusy || !canChange || seconds == chat.timerOf(room)) return;
    try {
      await runBusyFuture(chat.setTimer(room, seconds), throwException: true);
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t(e.offline ? 'chat.offline' : 'auth.err.generic'));
    }
  }
}

class TimerView extends StackedView<TimerViewModel> {
  const TimerView({super.key, required this.room});

  final String room;

  @override
  Widget builder(BuildContext context, TimerViewModel m, Widget? child) {
    final soft = context.oc.inkSoft, now = m.chat.timerOf(room);
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('timer.title'),
      about: m.chat.titleOf(room),
      gap: OcSpace.s,
      children: [
        OcInset(Text(m.t('timer.body'), style: OcType.body.copyWith(color: soft))),
        for (final e in ChatService.timers.entries)
          if (m.canChange || e.key == now)
            OcInset(OcChoiceCard(key: Key('timer-${e.key}'), title: m.t(e.value), selected: e.key == now, onTap: () => m.pick(e.key))),
        if (!m.canChange) OcInset(Text(m.roomText(m.chat.groupOf(room)?.kind, 'timer.adminsOnly'), key: const Key('timer-admins'), style: OcType.body.copyWith(color: soft))),
        OcInset(Text(m.t('timer.limits'), style: OcType.meta.copyWith(color: soft))),
      ],
    );
  }

  @override
  TimerViewModel viewModelBuilder(BuildContext context) => TimerViewModel(room: room);
}
