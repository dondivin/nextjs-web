import 'package:flutter/material.dart';

import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../utils/gradient.dart';
import '../../common/oc_room_form.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'widgets.dart';

/// The page of a group or of a channel (`OcRoomForm`): a new one, or its settings. The picture, the name and [fields]; then the
/// settings, folded away while it is new. What is in them is said by each page, made of the parts below
/// ([OcRoomColours], [OcRoomWhoSees], [OcRoomHowToJoin], [OcRoomPreview], [OcRoomQuestions], [OcRoomWords]).
class OcRoomFormPage extends StatelessWidget {
  const OcRoomFormPage({super.key, required this.m, required this.title, this.intro, this.fields = const [], this.before, required this.settings});

  final OcRoomForm m;
  final String title;

  /// what it is, under its picture
  final String? intro;

  /// under the name
  final List<Widget> fields;

  /// between the fields and the settings
  final Widget? before;
  final List<Widget> settings;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcPage(
      wrong: m.wrong,
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: title,
      about: m.creating ? null : m.chat.titleOf(OcRoomIds.group(m.groupId!)),
      gap: 0,
      actions: [OcButton(key: const ValueKey('room.save'), label: m.t(m.creating ? 'rooms.create' : 'rooms.save'), busy: m.isBusy, onTap: m.save, expand: true)],
      children: [
        const SizedBox(height: OcSpace.l),
        OcPictureEdit(
          picture: ListenableBuilder(listenable: m.field('name'), builder: (_, _) => OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, fresh: m.freshPhoto, size: 96)),
          has: m.hasPhoto,
          add: m.t('rooms.photoAdd'),
          change: m.t('rooms.photoChange'),
          remove: m.t('app.removePhoto'),
          onPick: m.isBusy ? null : m.pickPhoto,
          onRemove: m.isBusy ? null : m.dropPhoto,
        ),
        if (intro case final words?) ...[
          const SizedBox(height: OcSpace.m),
          OcInset(Text(words, textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.inkSoft))),
        ],
        if (m.creating) const SizedBox(height: OcSpace.l) else OcSectionTitle(m.t('gi.about')),
        OcInset(Column(children: [
          OcTextField(key: const ValueKey('room.name'), controller: m.field('name'), label: m.t('rooms.name'), hint: m.word('rooms.namePh'), error: m.errors['name'], maxLength: 60),
          for (final x in fields) ...[const SizedBox(height: OcSpace.s), x],
        ])),
        ?before,
        if (m.creating) ...[
          const SizedBox(height: OcSpace.l),
          OcInset(_Ready(m: m)),
          const SizedBox(height: OcSpace.m),
          OcInset(Text(m.chat.canEdit ? m.word('rooms.newIntroTeam') : m.word('rooms.owns', {'n': m.chat.perms?.maxRooms ?? 0}), style: OcType.meta.copyWith(color: p.inkSoft))),
        ],
        OcComing(key: const ValueKey('room.folded'), child: !m.showSettings ? null : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: settings)),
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
}

/// A new one is ready as it is: what it will be, in a few lines. A tap opens all its settings.
class _Ready extends StatelessWidget {
  const _Ready({required this.m});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      button: true,
      expanded: m.settingsOpen,
      child: OcPressable(
        key: const ValueKey('room.settings'),
        onTap: () {
          m.toggleSettings();
          if (m.settingsOpen) ocFollowOpening(context);
        },
        scale: .98,
        child: OcSurface(
          kind: OcSurfaceKind.card,
          radius: 22,
          padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.m, OcSpace.m),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.t('rooms.tabSettings'), style: OcType.name.copyWith(color: p.ink)),
                Text(m.t('rooms.ready'), style: OcType.meta.copyWith(color: p.inkSoft)),
                const SizedBox(height: 4),
                for (final (what, how) in m.readyLines)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text.rich(TextSpan(children: [TextSpan(text: '$what  '), TextSpan(text: how, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700))]), style: OcType.meta.copyWith(color: p.inkSoft)),
                  ),
              ]),
            ),
            const SizedBox(width: OcSpace.s),
            AnimatedRotation(turns: m.settingsOpen ? .5 : 0, duration: context.motion(OcMotion.turn), curve: OcMotion.curve, child: Icon(Icons.expand_more_rounded, color: p.inkSoft)),
          ]),
        ),
      ),
    );
  }
}

/// What it is about.
class OcRoomDescription extends StatelessWidget {
  const OcRoomDescription(this.m, {super.key});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) => OcTextField(key: const ValueKey('room.description'), controller: m.field('description'), label: m.t('rooms.description'), hint: m.word('rooms.descriptionPh'), maxLines: 4, maxLength: 300);
}

/// Its rules.
class OcRoomRules extends StatelessWidget {
  const OcRoomRules(this.m, {super.key});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) => OcTextField(key: const ValueKey('room.rules'), controller: m.field('rules'), label: m.word('rooms.rules'), hint: m.word('rooms.rulesPh'), maxLines: 6, maxLength: 1000);
}

/// The colours of its picture, and of its chat.
class OcRoomColours extends StatelessWidget {
  const OcRoomColours(this.m, {super.key});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OcSectionTitle(m.t('app.colours')),
        OcInset(Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (i, g) in OcGradient.roomColors.indexed)
            OcPressable(
              onTap: () => m.set(() => m.gradient = g),
              selected: m.gradient == g,
              label: '${m.t('app.colours')} ${i + 1}',
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: OcGradient.parse(g), border: m.gradient == g ? Border.all(color: context.oc.ink, width: 3) : null),
              ),
            ),
        ])),
      ]);
}

/// Some choices of which one is taken: what each means is under it.
class _Choices<T> extends StatelessWidget {
  const _Choices({required this.title, required this.now, required this.of, required this.onPick});

  final String title;
  final T now;
  final List<(T, String, String)> of;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OcSectionTitle(title),
        for (final (value, what, hint) in of)
          Padding(padding: const EdgeInsets.fromLTRB(OcSpace.screen, 0, OcSpace.screen, OcSpace.s), child: OcChoiceCard(title: what, hint: hint, selected: value == now, onTap: () => onPick(value))),
      ]);
}

/// Who can see a group, find a channel. [closed]: it can't be for everyone (an encrypted group).
class OcRoomWhoSees extends StatelessWidget {
  const OcRoomWhoSees(this.m, {super.key, this.closed = false});
  final OcRoomForm m;
  final bool closed;

  @override
  Widget build(BuildContext context) => _Choices(
        title: m.word('rooms.vis'),
        now: m.visibility,
        of: [for (final v in const [ApiGroupVis.public, ApiGroupVis.members, ApiGroupVis.hidden]) if (!closed || v != ApiGroupVis.public) (v, m.word('rooms.vis.${v.wire}'), m.word('rooms.vis.${v.wire}Hint'))],
        onPick: (v) => m.set(() => m.visibility = v),
      );
}

/// How people join a group, follow a channel. [closed]: nobody walks in (an encrypted group).
class OcRoomHowToJoin extends StatelessWidget {
  const OcRoomHowToJoin(this.m, {super.key, this.closed = false});
  final OcRoomForm m;
  final bool closed;

  @override
  Widget build(BuildContext context) => _Choices(
        title: m.word('rooms.join'),
        now: m.join,
        of: [for (final v in const [ApiGroupJoin.open, ApiGroupJoin.request, ApiGroupJoin.invite]) if (!closed || v != ApiGroupJoin.open) (v, m.word('rooms.join.${v.wire}'), m.word('rooms.join.${v.wire}Hint'))],
        onPick: (v) => m.set(() => m.join = v),
      );
}

/// It can be read before joining or following (a row of its card of switches).
class OcRoomPreview extends StatelessWidget {
  const OcRoomPreview(this.m, {super.key});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) => OcSwitchRow(
        title: m.word('rooms.preview'),
        hint: m.word(m.visibility == ApiGroupVis.hidden ? 'rooms.previewHiddenHint' : 'rooms.previewHint'),
        value: m.preview,
        onChanged: (v) => m.set(() => m.preview = v),
      );
}

/// What is said in it can be sent on to other chats (a row of its card of switches).
class OcRoomForwarding extends StatelessWidget {
  const OcRoomForwarding(this.m, {super.key});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) => OcSwitchRow(title: m.t('rooms.forward'), hint: m.word('rooms.forwardHint'), value: m.forward, onChanged: (v) => m.set(() => m.forward = v));
}

/// Words that can't be said in it.
class OcRoomWords extends StatelessWidget {
  const OcRoomWords(this.m, {super.key});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: OcSpace.l),
        child: OcInset(OcTextField(key: const ValueKey('room.words'), controller: m.field('words'), label: m.t('rooms.words'), hint: m.t('rooms.wordsPh'), help: m.word('rooms.wordsHint'), maxLines: 6)),
      );
}

/// What is asked of people who want in, and a button for one more.
class OcRoomQuestions extends StatelessWidget {
  const OcRoomQuestions(this.m, {super.key});
  final OcRoomForm m;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OcSectionTitle(m.word('app.questions')),
        OcInset(Text(m.word('app.questionsHint'), style: OcType.meta.copyWith(color: context.oc.inkSoft))),
        OcQuestionList(m: m),
        if (m.questions.length < OcRoomForm.maxQuestions)
          Padding(padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.m, OcSpace.screen, 0), child: Align(alignment: Alignment.centerLeft, child: OcButton(label: m.t('app.qAdd'), icon: Icons.add_rounded, kind: OcButtonKind.soft, onTap: m.addQuestion))),
      ]);
}
