import 'package:flutter/material.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../common/oc_room_form.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'widgets.dart';

/// The join questions: one that is added opens its room, one that is removed closes it.
class OcQuestionList extends StatefulWidget {
  const OcQuestionList({super.key, required this.m});
  final OcRoomForm m;

  @override
  State<OcQuestionList> createState() => _OcQuestionListState();
}

class _OcQuestionListState extends State<OcQuestionList> {
  /// with those on their way out
  late final List<OcQuestionDraft> _shown = [...widget.m.questions];
  late final Set<OcQuestionDraft> _first = {..._shown};

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    _shown.addAll(m.questions.where((q) => !_shown.contains(q)).toList());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final q in _shown)
        OcComing(
          key: ValueKey(q.key),
          arrives: !_first.contains(q),
          onGone: () => setState(() => _shown.remove(q)),
          child: m.questions.contains(q) ? _QuestionEditor(m: m, q: q, index: m.questions.indexOf(q)) : null,
        ),
    ]);
  }
}

class _QuestionEditor extends StatelessWidget {
  const _QuestionEditor({required this.m, required this.q, required this.index});
  final OcRoomForm m;
  final OcQuestionDraft q;
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.m, OcSpace.screen, 0),
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: 22,
        padding: const EdgeInsets.all(OcSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcTextField(key: ValueKey('${q.key}.text'), controller: m.field('${q.key}.text'), label: m.t('app.qText', {'n': index + 1}), error: m.errors['${q.key}.text'], maxLength: 120),
          const SizedBox(height: OcSpace.s),
          OcSegmented(
            items: [m.t('app.qChoice'), m.t('app.qShort')],
            selected: q.kind == ApiQuestionKind.choice ? 0 : 1,
            onSelect: (i) => m.set(() => q.kind = i == 0 ? ApiQuestionKind.choice : ApiQuestionKind.text),
          ),
          OcComing(child: q.kind != ApiQuestionKind.choice ? null : Padding(
            padding: const EdgeInsets.only(top: OcSpace.s),
            child: OcTextField(key: ValueKey('${q.key}.options'), controller: m.field('${q.key}.options'), label: m.t('app.qOptions'), error: m.errors['${q.key}.options'], maxLines: 6),
          )),
          OcSwitchRow(title: m.t('app.qRequired'), value: q.required, onChanged: (v) => m.set(() => q.required = v)),
          Padding(padding: const EdgeInsets.only(left: OcSpace.l, top: 4, bottom: OcSpace.s), child: Text(m.t('app.qBadge'), style: OcType.meta.copyWith(color: p.inkSoft))),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final b in [ApiQuestionBadge.none, ApiQuestionBadge.admins, ApiQuestionBadge.everyone])
              OcChip(label: m.t('app.qBadge.${b.wire}'), selected: q.badge == b, onTap: () => m.set(() => q.badge = b)),
          ]),
          Align(alignment: Alignment.centerRight, child: OcTextLink(label: m.t('app.qRemove'), muted: true, onTap: () => m.removeQuestion(q))),
        ]),
      ),
    );
  }
}
