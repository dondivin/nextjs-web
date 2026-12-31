import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../utils/gradient.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'room_form_viewmodel.dart';

/// E3 New group or channel · E4 Room settings.
class RoomFormView extends StackedView<RoomFormViewModel> {
  const RoomFormView({super.key, this.groupId, this.channel = false});

  final String? groupId;

  /// a new one starts as a channel ("New channel" in Updates)
  final bool channel;

  @override
  Widget builder(BuildContext context, RoomFormViewModel m, Widget? child) {
    final p = context.oc;
    Widget section(String text) => OcSectionTitle(text);
    Widget gap() => const SizedBox(height: OcSpace.s);
    Widget choice<T>(T value, T current, String title, String hint, void Function(T) set) =>
        Padding(padding: const EdgeInsets.only(bottom: OcSpace.s), child: OcChoiceCard(title: title, hint: hint, selected: value == current, onTap: () => m.set(() => set(value))));
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.creating ? m.t('app.newRoom') : m.t(m.kind == ApiGroupKind.channel ? 'app.channelSettings' : 'app.groupSettings'),
      about: m.creating ? null : m.chat.titleOf(OcRoomIds.group(groupId!)),
      gap: 0,
      actions: [OcButton(label: m.creating ? m.t('rooms.create') : m.t('rooms.save'), busy: m.isBusy, onTap: m.save, expand: true)],
      children: [
        if (m.creating) OcInset(Text(m.chat.canEdit ? m.t('rooms.newIntroTeam') : m.t('rooms.newIntro', {'n': m.chat.perms?.maxRooms ?? 0}), style: OcType.body.copyWith(color: p.inkSoft))),
        if (m.kinds.length > 1 && !(m.e2ee && !m.creating)) ...[
          section(m.t('rooms.kind')),
          OcInset(Column(children: [
            choice(ApiGroupKind.group, m.kind, m.t('rooms.kind.group'), m.t('rooms.kind.groupHint'), (v) => m.kind = v),
            choice(ApiGroupKind.channel, m.kind, m.t('rooms.kind.channel'), m.t('rooms.kind.channelHint'), (v) => m.kind = v),
          ])),
        ],
        section(m.t('gi.about')),
        OcInset(Column(children: [
          OcTextField(key: const ValueKey('room.name'), controller: m.field('name'), label: m.t('rooms.name'), hint: m.t('rooms.namePh'), error: m.errors['name'], maxLength: 60),
          gap(),
          OcTextField(key: const ValueKey('room.description'), controller: m.field('description'), label: m.t('rooms.description'), hint: m.t('rooms.descriptionPh'), maxLines: 4, maxLength: 300),
          gap(),
          OcTextField(controller: m.field('rules'), label: m.t('rooms.rules'), hint: m.t('rooms.rulesPh'), maxLines: 6, maxLength: 1000),
        ])),
        section(m.t('app.colours')),
        OcInset(Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (i, g) in OcGradient.roomColors.indexed)
            OcPressable(
              onTap: () => m.set(() => m.gradient = g),
              selected: m.gradient == g,
              label: '${m.t('app.colours')} ${i + 1}',
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: OcGradient.parse(g),
                  border: m.gradient == g ? Border.all(color: p.ink, width: 3) : null,
                ),
              ),
            ),
        ])),
        section(m.t('rooms.join')),
        OcInset(Column(children: [
          if (!(m.e2ee && !m.creating)) choice(ApiGroupJoin.open, m.join, m.t('rooms.join.open'), m.t('rooms.join.openHint'), (v) => m.join = v),
          choice(ApiGroupJoin.request, m.join, m.t('rooms.join.request'), m.t('rooms.join.requestHint'), (v) => m.join = v),
          choice(ApiGroupJoin.invite, m.join, m.t('rooms.join.invite'), m.t('rooms.join.inviteHint'), (v) => m.join = v),
        ])),
        section(m.t('rooms.vis')),
        OcInset(Column(children: [
          if (!(m.e2ee && !m.creating)) choice(ApiGroupVis.public, m.visibility, m.t('rooms.vis.public'), m.t('rooms.vis.publicHint'), (v) => m.visibility = v),
          choice(ApiGroupVis.members, m.visibility, m.t('rooms.vis.members'), m.t('rooms.vis.membersHint'), (v) => m.visibility = v),
          choice(ApiGroupVis.hidden, m.visibility, m.t('rooms.vis.hidden'), m.t('rooms.vis.hiddenHint'), (v) => m.visibility = v),
        ])),
        const SizedBox(height: OcSpace.s),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: 22,
          child: Column(children: [
            if (m.creating && m.kind == ApiGroupKind.group) ...[
              OcSwitchRow(
                key: const ValueKey('room.e2ee'),
                title: m.t('rooms.e2ee'),
                hint: m.e2eeAllowed ? m.t('rooms.e2eeHint') : m.t('rooms.e2eeNeeds'),
                value: m.e2ee,
                onChanged: m.e2eeAllowed ? (v) => m.set(() => m.e2ee = v) : null,
              ),
              Divider(height: 1, color: p.line),
            ] else if (m.e2ee) ...[
              OcListRow(leading: Icon(Icons.lock_outline_rounded, color: p.action), title: m.t('e2ee.encryptedGroup')),
              Divider(height: 1, color: p.line),
            ],
            if (!m.e2ee) ...[
              OcSwitchRow(
                title: m.t('rooms.preview'),
                hint: m.visibility == ApiGroupVis.hidden ? m.t('rooms.previewHiddenHint') : m.t('rooms.previewHint'),
                value: m.preview,
                onChanged: (v) => m.set(() => m.preview = v),
              ),
              Divider(height: 1, color: p.line),
            ],
            OcSwitchRow(title: m.t('rooms.forward'), hint: m.t('rooms.forwardHint'), value: m.forward, onChanged: (v) => m.set(() => m.forward = v)),
            if (m.kind == ApiGroupKind.group) ...[
              Divider(height: 1, color: p.line),
              OcSwitchRow(
                key: const ValueKey('room.contact'),
                title: m.t('rooms.contact'),
                hint: m.t('rooms.contactHint'),
                value: m.contact,
                onChanged: (v) => m.set(() => m.contact = v),
              ),
            ],
          ]),
        )),
        section(m.t('app.questions')),
        OcInset(Text(m.t('app.questionsHint'), style: OcType.meta.copyWith(color: p.inkSoft))),
        for (var i = 0; i < m.questions.length; i++) _QuestionEditor(m: m, q: m.questions[i], index: i),
        if (m.questions.length < RoomFormViewModel.maxQuestions)
          Padding(padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.m, OcSpace.screen, 0), child: Align(alignment: Alignment.centerLeft, child: OcButton(label: m.t('app.qAdd'), icon: Icons.add_rounded, kind: OcButtonKind.soft, onTap: m.addQuestion))),
        const SizedBox(height: OcSpace.l),
        OcInset(OcTextField(controller: m.field('words'), label: m.t('rooms.words'), hint: m.t('rooms.wordsPh'), help: m.t('rooms.wordsHint'), maxLines: 6)),
        if (!m.creating && m.canRemove) ...[
          const SizedBox(height: OcSpace.l),
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: OcListRow(leading: Icon(Icons.delete_outline_rounded, color: p.bad), title: m.t('app.dangerZone'), danger: true, onTap: m.remove),
          )),
        ],
        const SizedBox(height: OcSpace.l),
      ],
    );
  }

  @override
  RoomFormViewModel viewModelBuilder(BuildContext context) => RoomFormViewModel(groupId: groupId, channel: channel);
}

class _QuestionEditor extends StatelessWidget {
  const _QuestionEditor({required this.m, required this.q, required this.index});
  final RoomFormViewModel m;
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
          if (q.kind == ApiQuestionKind.choice) ...[
            const SizedBox(height: OcSpace.s),
            OcTextField(key: ValueKey('${q.key}.options'), controller: m.field('${q.key}.options'), label: m.t('app.qOptions'), error: m.errors['${q.key}.options'], maxLines: 6),
          ],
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
