import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'person_viewmodel.dart';

/// D1 Person card (D1t team, D1c chatting, D1s sent, D1r wants to chat, D1b blocked).
class PersonView extends StackedView<PersonViewModel> {
  const PersonView({super.key, required this.uid});

  final String uid;

  @override
  Widget builder(BuildContext context, PersonViewModel m, Widget? child) {
    final p = context.oc;
    final tag = m.tag;
    final busy = m.isBusy;
    Widget main(String label, VoidCallback onTap, {IconData? icon}) => OcButton(label: label, icon: icon, busy: busy, onTap: onTap);
    Widget soft(String label, VoidCallback onTap, {bool danger = false}) => OcButton(label: label, kind: danger ? OcButtonKind.danger : OcButtonKind.soft, onTap: busy ? null : onTap);
    final actions = <Widget>[
      ...switch (m.relation) {
        OcRelation.me || OcRelation.cantPm || OcRelation.closed => [main(m.t('pm.done'), m.close)],
        OcRelation.signedOut => [main(m.t('auth.submitSignIn'), m.signIn), soft(m.t('auth.notNow'), m.close)],
        OcRelation.team => [main(m.t('pm.messageTeam'), m.messageTeam, icon: Icons.chat_bubble_outline_rounded)],
        OcRelation.open => [main(m.t('pm.message'), m.message, icon: Icons.chat_bubble_outline_rounded)],
        OcRelation.askFirst => [main(m.t('pm.send'), m.askToChat, icon: Icons.waving_hand_outlined)],
        OcRelation.sent => [soft(m.t('pm.cancel'), m.cancelRequest)],
        OcRelation.received => [main(m.t('pm.accept'), m.accept), soft(m.t('pm.decline'), m.decline)],
        OcRelation.chatting => [main(m.t('pm.openChat'), m.openChat, icon: Icons.chat_bubble_outline_rounded)],
        OcRelation.blocked => [soft(m.t('pm.unblock'), m.unblock)],
      },
    ];
    return OcPage(
      back: m.close,
      backLabel: m.t('app.back'),
      top: OcSpace.l,
      gap: OcSpace.l,
      children: [
        Center(
          // (no photo: the picture is not a button, so it is not faded like one)
          child: m.photo == null
              ? OcAvatar(name: m.name, gradient: m.gradient, size: 100, online: m.online && m.relation != OcRelation.me)
              : OcPressable(
                  onTap: m.openPhoto,
                  label: m.t('chat.viewImage'),
                  child: OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 100, online: m.online && m.relation != OcRelation.me),
                ),
        ),
        Column(children: [
          Semantics(header: true, child: Text(m.name, textAlign: TextAlign.center, style: OcType.title.copyWith(fontSize: 26, color: p.ink))),
          if (m.handle != null) ...[const SizedBox(height: 2), SelectableText(m.handle!, key: const Key('person-handle'), style: OcType.meta.copyWith(color: p.action))],
          if (m.about != null) ...[
            const SizedBox(height: OcSpace.s),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.xl),
              child: Text(m.about!, key: const Key('person-about'), textAlign: TextAlign.center, style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.ink)),
            ),
          ],
          if (m.presence.isNotEmpty) ...[const SizedBox(height: 4), Text(m.presence, style: OcType.meta.copyWith(color: m.online ? p.ok : p.inkSoft))],
          if (tag != null || m.badge != null) ...[
            const SizedBox(height: OcSpace.s),
            Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
              if (tag != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: tag.good ? p.ok.withValues(alpha: .15) : tag.bad ? p.bad.withValues(alpha: .12) : p.soft, borderRadius: OcShapes.r(12)),
                  child: Text(tag.text, style: OcType.label.copyWith(fontSize: 12.5, color: tag.good ? p.ok : tag.bad ? p.bad : p.inkSoft)),
                ),
              if (m.badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: (m.badgeColor() ?? p.action).withValues(alpha: .14), borderRadius: OcShapes.r(12)),
                  child: Text(m.badge!.label, style: OcType.label.copyWith(fontSize: 12.5, color: m.badgeColor() ?? p.action)),
                ),
            ]),
          ],
        ]),
        if (m.theirNote != null)
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            padding: const EdgeInsets.all(OcSpace.l),
            child: Column(children: [
              Text(m.t('app.theirMessage'), style: OcType.meta.copyWith(color: p.inkSoft)),
              const SizedBox(height: 6),
              Text(m.theirNote!, textAlign: TextAlign.center, style: OcType.message.copyWith(fontSize: 15.5, color: p.ink)),
            ]),
          )),
        OcInset(Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, alignment: WrapAlignment.center, children: actions)),
        if (m.cardText != null)
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            padding: const EdgeInsets.all(OcSpace.l),
            child: Text(m.cardText!, style: OcType.body.copyWith(fontWeight: FontWeight.w400, height: 1.45, color: p.ink)),
          )),
        if (m.showSecurityCode)
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: OcListRow(
              leading: Icon(m.verified ? Icons.verified_user_rounded : Icons.lock_outline_rounded, color: m.verified ? p.ok : p.action),
              title: m.t('e2ee.securityCode'),
              subtitle: m.verified ? m.t('e2ee.verified') : null,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: m.openSecurityCode,
            ),
          )),
        if (m.relation == OcRelation.chatting || m.relation == OcRelation.received || m.relation == OcRelation.askFirst || m.relation == OcRelation.open || m.relation == OcRelation.sent)
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: OcListRow(
              leading: Icon(Icons.person_off_outlined, color: p.bad),
              title: m.t('app.blockName', {'name': m.name}),
              danger: true,
              onTap: busy ? null : m.block,
            ),
          )),
      ],
    );
  }

  @override
  PersonViewModel viewModelBuilder(BuildContext context) => PersonViewModel(uid: uid);
}
