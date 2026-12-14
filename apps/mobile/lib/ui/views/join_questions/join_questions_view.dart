import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'join_questions_viewmodel.dart';

/// E2 Join a group: rules + questions.
class JoinQuestionsView extends StackedView<JoinQuestionsViewModel> {
  const JoinQuestionsView({super.key, required this.groupId, this.edit = false});

  final String groupId;
  final bool edit;

  @override
  Widget builder(BuildContext context, JoinQuestionsViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: edit ? m.t('app.answersTitle') : m.t('app.joinTitle', {'name': m.name}),
      actions: [OcButton(label: edit ? m.t('rooms.save') : m.t('app.sendAnswers'), busy: m.isBusy, onTap: m.send, expand: true)],
      children: [
        OcInset(Text(m.t('app.answersIntro', {'name': m.name}), style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.inkSoft))),
        if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
        if (m.rules.isNotEmpty)
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            padding: const EdgeInsets.all(OcSpace.l),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.t('groups.rulesTitle'), style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.ink)),
              const SizedBox(height: 6),
              Text(m.rules, style: OcType.body.copyWith(fontWeight: FontWeight.w400, height: 1.45, color: p.ink)),
            ]),
          )),
        for (final q in m.questions)
          OcInset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (q.kind == ApiQuestionKind.choice) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('${q.text}${q.required ? ' · ${m.t('app.required')}' : ''}', style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.ink)),
              ),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final o in q.options) OcChip(label: o, selected: m.choices[q.id] == o, onTap: () => m.pick(q.id, o))]),
              if (m.errors[q.id] != null) Padding(padding: const EdgeInsets.only(left: 4, top: 6), child: Text(m.errors[q.id]!, style: OcType.meta.copyWith(color: p.bad))),
            ] else
              OcTextField(
                controller: m.field(q.id),
                label: '${q.text}${q.required ? ' · ${m.t('app.required')}' : ''}',
                hint: m.t('app.yourAnswer'),
                error: m.errors[q.id],
                maxLength: JoinQuestionsViewModel.answerMax,
              ),
            if (m.badgeNote(q) != null) Padding(padding: const EdgeInsets.only(left: 4, top: 6), child: Text(m.badgeNote(q)!, style: OcType.meta.copyWith(color: p.inkSoft))),
          ])),
      ],
    );
  }

  @override
  JoinQuestionsViewModel viewModelBuilder(BuildContext context) => JoinQuestionsViewModel(groupId: groupId, edit: edit);
}
