import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/poll.dart';
import '../../../services/chat_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// What the page gives back: the conversation sends it.
typedef OcNewPoll = ({String question, List<String> options, bool multi});

/// New poll: the question, 2 to 12 answers (an empty field is always there for the next one), several answers or one.
class PollNewViewModel extends ReactiveViewModel with OcTexts {
  PollNewViewModel({required this.room});

  final String room;
  final chat = locator<ChatService>();
  final question = TextEditingController();
  final options = [for (var i = 0; i < OcPoll.optionsMin; i++) TextEditingController()];
  bool multi = false;

  /// why it can't be sent (shown after Send)
  String? refusal;

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  List<String> get answers => [for (final o in options) if (_clean(o.text).isNotEmpty) _clean(o.text)];
  static String _clean(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

  bool get canSend => question.text.trim().isNotEmpty && answers.length >= OcPoll.optionsMin;

  void typed() {
    refusal = null;
    if (options.last.text.trim().isNotEmpty && options.length < OcPoll.optionsMax) options.add(TextEditingController());
    rebuildUi();
  }

  void setMulti() {
    multi = !multi;
    rebuildUi();
  }

  void send() {
    if (!canSend) return;
    final q = question.text.trim(), list = answers;
    // (an emoji counts for more on the server than in the field)
    final long = q.length > OcPoll.questionMax ? OcPoll.questionMax : list.any((x) => x.length > OcPoll.optionMax) ? OcPoll.optionMax : null;
    refusal = long != null
        ? t('chat.err.tooLong', {'n': long})
        : {for (final x in list) x.toLowerCase()}.length != list.length
        ? t('poll.err.same')
        : [q, ...list].map((x) => chat.problem(room, x)).nonNulls.firstOrNull;
    if (refusal != null) return rebuildUi();
    final OcNewPoll poll = (question: q, options: list, multi: multi);
    locator<NavigationService>().back(result: poll);
  }

  @override
  void dispose() {
    question.dispose();
    for (final o in options) {
      o.dispose();
    }
    super.dispose();
  }
}

class PollNewView extends StackedView<PollNewViewModel> {
  const PollNewView({super.key, required this.room});

  final String room;

  @override
  Widget builder(BuildContext context, PollNewViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('poll.title'),
      about: m.chat.titleOf(room),
      gap: OcSpace.m,
      actions: [
        if (m.refusal case final why?) Text(why, key: const Key('poll-error'), textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.bad)),
        OcButton(key: const Key('poll-send'), label: m.t('poll.send'), icon: Icons.send_rounded, expand: true, onTap: m.canSend ? m.send : null),
      ],
      children: [
        OcInset(OcTextField(key: const Key('poll-question'), controller: m.question, hint: m.t('poll.question'), maxLength: OcPoll.questionMax, maxLines: 3, autofocus: true, onChanged: (_) => m.typed())),
        for (final (i, o) in m.options.indexed)
          OcInset(OcTextField(
            key: Key('poll-option-$i'),
            controller: o,
            hint: i < OcPoll.optionsMin ? m.t('poll.option', {'n': i + 1}) : m.t('poll.optionAdd'),
            maxLength: OcPoll.optionMax,
            onChanged: (_) => m.typed(),
          )),
        OcListRow(
          key: const Key('poll-multi'),
          title: m.t('poll.multi'),
          trailing: OcMark(m.multi, square: true),
          onTap: m.setMulti,
        ),
        OcInset(Text(m.t('poll.whoSees'), style: OcType.meta.copyWith(color: p.inkSoft))),
      ],
    );
  }

  @override
  PollNewViewModel viewModelBuilder(BuildContext context) => PollNewViewModel(room: room);
}
