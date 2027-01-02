import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_media_spots.dart';
import '../../common/oc_room_media.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'person_viewmodel.dart';

/// D1 Person card (D1t team, D1c chatting, D1s sent, D1r wants to chat, D1b blocked).
class PersonView extends StackedView<PersonViewModel> {
  const PersonView({super.key, required this.uid, this.room});

  final String uid;

  /// the group it was opened from: what they answered there shows too
  final String? room;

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
    final media = m.chatting ? m.media : const [];
    Widget card(Widget child, {EdgeInsets? padding}) => OcInset(OcSurface(kind: OcSurfaceKind.card, radius: 22, padding: padding, child: child));
    return OcPage(
      back: m.close,
      backLabel: m.t('app.back'),
      top: OcSpace.m,
      gap: OcSpace.l,
      children: [
        // ---- who: picture, name, @username, last seen ----
        Column(children: [
          // (no photo: the picture is not a button, so it is not faded like one)
          m.photo == null
              ? OcAvatar(name: m.name, gradient: m.gradient, size: 108, online: m.online && m.relation != OcRelation.me)
              : OcPressable(
                  onTap: m.openPhoto,
                  label: m.t('chat.viewImage'),
                  child: OcMediaSpot(spots: m.spots, id: OcOnePhoto.id, corners: BorderRadius.circular(54), child: OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 108, online: m.online && m.relation != OcRelation.me)),
                ),
          const SizedBox(height: OcSpace.m),
          Semantics(header: true, child: Text(m.name, textAlign: TextAlign.center, style: OcType.title.copyWith(color: p.ink))),
          if (m.handle != null) ...[const SizedBox(height: 2), SelectableText(m.handle!, key: const Key('person-handle'), style: OcType.body.copyWith(color: p.action))],
          OcComing(
            child: m.presence.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Center(child: OcChange(value: m.presence, child: Text(m.presence, textAlign: TextAlign.center, style: OcType.meta.copyWith(color: m.online ? p.ok : p.inkSoft)))),
                  ),
          ),
          // (someone I chat with needs no "You chat": the page says it)
          if ((tag != null && !m.chatting) || m.badge != null || m.answers.isNotEmpty) ...[
            const SizedBox(height: OcSpace.s),
            OcInset(Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
              if (tag != null && !m.chatting)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: tag.good ? p.ok.withValues(alpha: .15) : tag.bad ? p.bad.withValues(alpha: .12) : p.soft, borderRadius: OcShapes.r(12)),
                  child: Text(tag.text, style: OcType.label.copyWith(color: tag.good ? p.ok : tag.bad ? p.bad : p.inkSoft)),
                ),
              if (m.badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: (m.badgeColor() ?? p.action).withValues(alpha: .14), borderRadius: OcShapes.r(12)),
                  child: Text(m.badge!.label, style: OcType.label.copyWith(color: m.badgeColor() ?? p.action)),
                ),
              for (final a in m.answers)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(border: Border.all(color: p.inkSoft.withValues(alpha: .45)), borderRadius: OcShapes.r(12)),
                  child: Text(a, style: OcType.label.copyWith(color: p.inkSoft)),
                ),
            ])),
          ],
        ]),
        // ---- what I can do: Message · Voice · Video · Search (someone I chat with), else the relation's buttons ----
        if (m.chatting)
          OcInset(OcPageActions([
            OcPageAction(key: const Key('person-message'), icon: Icons.chat_bubble_outline_rounded, label: m.t('pm.message'), onTap: m.openChat),
            if (m.canCall) ...[
              OcPageAction(key: const Key('person-voice'), icon: Icons.call_outlined, label: m.t('person.voice'), onTap: m.voiceCall),
              OcPageAction(key: const Key('person-video'), icon: Icons.videocam_outlined, label: m.t('person.video'), onTap: m.videoCall),
            ],
            OcPageAction(key: const Key('person-search'), icon: Icons.search_rounded, label: m.t('person.search'), onTap: m.searchChat),
          ]))
        else
          OcInset(Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, alignment: WrapAlignment.center, children: actions)),
        if (m.theirNote != null)
          card(
            Column(children: [
              Text(m.t('app.theirMessage'), style: OcType.meta.copyWith(color: p.inkSoft)),
              const SizedBox(height: 6),
              Text(m.theirNote!, textAlign: TextAlign.center, style: OcType.message.copyWith(color: p.ink)),
            ]),
            padding: const EdgeInsets.all(OcSpace.l),
          ),
        if (m.cardText != null) card(Text(m.cardText!, style: OcType.body.copyWith(height: 1.45, color: p.ink)), padding: const EdgeInsets.all(OcSpace.l)),
        // ---- About ----
        if (m.about != null)
          card(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.t('profile.about'), style: OcType.meta.copyWith(color: p.inkSoft)),
              const SizedBox(height: 4),
              Text(m.about!, key: const Key('person-about'), style: OcType.body.copyWith(color: p.ink)),
            ]),
            padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.l, OcSpace.m),
          ),
        // ---- our photos and videos ----
        if (media.isNotEmpty)
          card(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: OcSpace.m),
                child: Row(children: [
                  Expanded(child: Text(m.t('person.media'), style: OcType.meta.copyWith(color: p.inkSoft))),
                  if (!m.gallery.more) Text('${media.length}', style: OcType.meta.copyWith(color: p.inkSoft, fontFeatures: const [FontFeature.tabularFigures()])),
                ]),
              ),
              const SizedBox(height: OcSpace.s),
              SizedBox(
                height: PersonViewModel.thumb,
                child: ListView.separated(
                  key: const Key('person-media'),
                  controller: m.strip,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: OcSpace.m),   // (it slides to the edges of the card)
                  itemCount: media.length,
                  separatorBuilder: (_, _) => const SizedBox(width: PersonViewModel.thumbGap),
                  itemBuilder: (_, i) => OcMediaSpot(
                    spots: m.spots,
                    id: OcRoomMedia.spotOf(media[i]),
                    corners: OcShapes.r(12),
                    child: _Thumb(message: media[i], url: m.previewOf(media[i]), label: m.t(media[i].video == null ? 'chat.viewImage' : 'up.play'), onTap: () => m.openMedia(media[i])),
                  ),
                ),
              ),
            ]),
            padding: const EdgeInsets.symmetric(vertical: OcSpace.m),
          ),
        // ---- this chat: notifications, encryption ----
        if (m.chatting)
          card(Column(children: [
            OcListRow(
              key: const Key('person-mute'),
              leading: Icon(m.muted ? Icons.notifications_off_outlined : Icons.notifications_none_rounded, color: p.action),
              title: m.t('push.muteGroup'),
              trailing: OcSwitch(value: m.muted, onChanged: busy ? null : m.setMuted, label: m.t('push.muteGroup')),
              onTap: busy ? null : () => m.setMuted(!m.muted),
            ),
            Divider(height: 1, indent: 56, color: p.line),
            OcListRow(
              key: const Key('person-wallpaper'),
              leading: Icon(Icons.wallpaper_rounded, color: p.action),
              title: m.t('app.themeWall'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: m.openWallpaper,
            ),
            if (m.canTranslate) ...[
              Divider(height: 1, indent: 56, color: p.line),
              OcListRow(
                key: const Key('person-translate'),
                leading: Icon(Icons.translate_rounded, color: p.action),
                title: m.t('tr.chat'),
                subtitle: m.translated,
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: m.openTranslate,
              ),
            ],
            if (m.showTimer) ...[
              Divider(height: 1, indent: 56, color: p.line),
              OcListRow(
                key: const Key('person-timer'),
                leading: Icon(Icons.timer_outlined, color: p.action),
                title: m.t('timer.title'),
                subtitle: m.timer,
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: m.openTimer,
              ),
            ],
            if (m.showSecurityCode) ...[
              Divider(height: 1, indent: 56, color: p.line),
              OcListRow(
                key: const Key('person-encryption'),
                leading: Icon(m.verified ? Icons.verified_user_outlined : Icons.lock_outline_rounded, color: m.verified ? p.ok : p.action),
                title: m.t('e2ee.title'),
                subtitle: m.verified ? m.t('e2ee.verifiedLine') : m.t('e2ee.tapToVerify'),
                subtitleLines: 3,
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: m.openSecurityCode,
              ),
            ],
          ])),
        if (m.relation == OcRelation.chatting || m.relation == OcRelation.received || m.relation == OcRelation.askFirst || m.relation == OcRelation.open || m.relation == OcRelation.sent)
          card(OcListRow(
            leading: Icon(Icons.block_rounded, color: p.bad),
            title: m.t('app.blockName', {'name': m.name}),
            danger: true,
            onTap: busy ? null : m.block,
          )),
      ],
    );
  }

  @override
  PersonViewModel viewModelBuilder(BuildContext context) => PersonViewModel(uid: uid, room: room);
}

/// One of our photos or videos, small and square (its preview; a play mark on a video).
class _Thumb extends StatelessWidget {
  const _Thumb({required this.message, required this.url, required this.label, required this.onTap});

  final ApiMessage message;
  final String? url;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OcPressable(
      onTap: onTap,
      label: label,
      scale: .96,
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: OcShapes.r(12),
          child: Stack(fit: StackFit.expand, children: [
            OcSmallPhoto(url: url, thumb: message.image?.thumb ?? message.video?.thumb),
            if (message.video != null) const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 28)),
          ]),
        ),
      ),
    );
  }
}
