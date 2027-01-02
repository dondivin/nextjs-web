import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

import '../../../services/call_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'group_call_viewmodel.dart';

/// A call of several people, full screen and dark like a one-to-one call: the group (or, without one, the people) and the
/// time at the top, a tile for everybody (their camera, or their photo), and the buttons. While it rings: who calls,
/// Decline and Join. Without a group more people can be added, and those whose phone rings have a tile too.
class GroupCallView extends StackedView<GroupCallViewModel> {
  const GroupCallView({super.key});

  @override
  void onViewModelReady(GroupCallViewModel viewModel) => viewModel.start();

  @override
  Widget builder(BuildContext context, GroupCallViewModel m, Widget? child) {
    final title = m.title;
    return OcPageNotes(id: CallService.page, child: AnnotatedRegion<SystemUiOverlayStyle>(value: ocBars(dark: true), child: PopScope(
      canPop: m.over,
      child: Scaffold(
        backgroundColor: ocCallGround,
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: context.motion(OcMotion.pop),
            reverseDuration: context.motion(OcMotion.leave),
            layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [for (final b in before) IgnorePointer(child: ExcludeSemantics(child: b)), ?now]),
            child: m.ringing ? _Ringing(m, title) : _InCall(m, title),
          ),
        ),
      ),
    )));
  }

  @override
  GroupCallViewModel viewModelBuilder(BuildContext context) => GroupCallViewModel();
}

final _dim = Colors.white.withValues(alpha: .72);

class _Encrypted extends StatelessWidget {
  const _Encrypted(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline_rounded, size: 14, color: _dim),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: OcType.meta.copyWith(color: _dim))),
        ],
      );
}

class _Ringing extends StatelessWidget {
  const _Ringing(this.m, this.name);
  final GroupCallViewModel m;
  final String name;

  @override
  Widget build(BuildContext context) {
    final g = m.group;
    return Column(
      children: [
        const SizedBox(height: OcSpace.l),
        _Encrypted(m.t('calls.encrypted')),
        const SizedBox(height: OcSpace.m),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
          child: Text(name, key: const Key('gcall-name'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.big.copyWith(color: Colors.white)),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
          child: Text(m.ringLine, key: const Key('gcall-ring-line'), textAlign: TextAlign.center, style: OcType.body.copyWith(color: _dim)),
        ),
        const SizedBox(height: 2),
        Text(m.kindLine, style: OcType.meta.copyWith(color: _dim)),
        const Spacer(),
        OcPulse(size: 230, child: OcAvatar(name: g.name, gradient: g.gradient, photo: g.photo, size: 128)),
        const Spacer(flex: 2),
        const OcPageNoteSlot(night: true, padding: EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.l)),
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.xl),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              OcCallButton(key: const Key('gcall-decline'), icon: Icons.call_end_rounded, label: m.t('calls.decline'), color: ocCallRed, onTap: m.decline, big: true),
              OcCallButton(key: const Key('gcall-accept'), icon: m.video ? Icons.videocam_rounded : Icons.call_rounded, label: m.t('gcall.join'), color: ocCallGreen, onTap: m.accept, big: true),
            ],
          ),
        ),
      ],
    );
  }
}

class _InCall extends StatelessWidget {
  const _InCall(this.m, this.name);
  final GroupCallViewModel m;
  final String name;

  @override
  Widget build(BuildContext context) {
    final tiles = m.tiles;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.l, OcSpace.m),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, key: const Key('gcall-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.heading.copyWith(color: Colors.white)),
                    const SizedBox(height: 2),
                    Text(
                      m.status,
                      key: const Key('gcall-status'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OcType.small.copyWith(color: _dim, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: OcSpace.m),
              Icon(Icons.lock_outline_rounded, size: 18, color: _dim, semanticLabel: m.t('calls.encrypted')),
              if (m.mayGrow) ...[const SizedBox(width: OcSpace.s), OcCallAdd(key: const Key('gcall-add'), label: m.t('gcall.add'), onTap: m.addPeople)],
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.m),
            child: _Tiles(m, tiles),
          ),
        ),
        const SizedBox(height: OcSpace.l),
        const OcPageNoteSlot(night: true, padding: EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.l)),
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.xl),
          child: OcCallButtons(
            children: [
              OcCallButton(key: const Key('gcall-speaker'), icon: m.audioShown, label: m.audioLabel, on: m.audioShown != Icons.volume_down_rounded && m.audioShown != Icons.phone_in_talk_rounded, onTap: m.active ? m.audio : null),
              OcCallButton(key: const Key('gcall-camera'), icon: m.cam ? Icons.videocam_rounded : Icons.videocam_off_rounded, label: m.t('calls.camera'), on: m.cam, onTap: m.active ? m.camera : null),
              if (m.cam) OcCallButton(key: const Key('gcall-flip'), icon: Icons.cameraswitch_rounded, label: m.t('calls.flip'), onTap: m.flip),
              OcCallButton(key: const Key('gcall-mute'), icon: m.muted ? Icons.mic_off_rounded : Icons.mic_none_rounded, label: m.muted ? m.t('calls.unmute') : m.t('calls.mute'), on: m.muted, onTap: m.over ? null : m.mute),
              OcCallButton(key: const Key('gcall-leave'), icon: Icons.call_end_rounded, label: m.leaveLabel, color: ocCallRed, onTap: m.over ? null : m.leave),
            ],
          ),
        ),
      ],
    );
  }
}

/// Everybody at once, in equal tiles that fill the screen: one under the other up to two people, two in a row from
/// three (an odd last one takes the whole row).
class _Tiles extends StatefulWidget {
  const _Tiles(this.m, this.tiles);
  final GroupCallViewModel m;
  final List<OcCallTile> tiles;

  @override
  State<_Tiles> createState() => _TilesState();
}

class _TilesState extends State<_Tiles> {
  /// who was here already: only somebody who joins pops in, not everybody who moves to make room
  late Set<String> _here = {for (final x in widget.tiles) x.uid};
  Set<String> _joined = const {};

  @override
  void didUpdateWidget(_Tiles old) {
    super.didUpdateWidget(old);
    final now = {for (final x in widget.tiles) x.uid};
    if (now.length == _here.length && now.containsAll(_here)) return;
    _joined = now.difference(_here);
    _here = now;
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m, tiles = widget.tiles;
    final across = tiles.length > 2 ? 2 : 1, rows = <List<OcCallTile>>[];
    for (var i = 0; i < tiles.length; i += across) {
      rows.add(tiles.sublist(i, (i + across).clamp(0, tiles.length)));
    }
    return Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: OcSpace.s),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (k, x) in row.indexed) ...[
                  if (k > 0) const SizedBox(width: OcSpace.s),
                  Expanded(child: OcPlop(key: ValueKey('plop-${x.uid}'), still: !_joined.contains(x.uid), child: _Tile(m, x, key: Key('gcall-tile-${x.uid}')))),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.m, this.x, {super.key});
  final GroupCallViewModel m;
  final OcCallTile x;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final picture = x.picture;
    return Semantics(
      label: m.tileLabel(x),
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: context.motion(OcMotion.swap),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: white.withValues(alpha: .07), borderRadius: BorderRadius.circular(20)),
          // who is talking: a green frame, bright enough on the dark screen
          foregroundDecoration: BoxDecoration(border: Border.all(color: ocCallGreen.withValues(alpha: x.talking ? 1 : 0), width: 3), borderRadius: BorderRadius.circular(20)),
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              fit: StackFit.expand,
              children: [
                if (picture != null)
                  picture
                else
                  Center(
                    child: AnimatedOpacity(
                      duration: context.motion(OcMotion.swap),
                      opacity: x.rings ? .45 : 1,   // (not here yet)
                      child: OcAvatar(name: m.avatarName(x.uid), gradient: x.who.gradient, photo: x.who.photo, size: (box.biggest.shortestSide * .42).clamp(40.0, 120.0)),
                    ),
                  ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: .5), borderRadius: BorderRadius.circular(14)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (x.muted) ...[const Icon(Icons.mic_off_rounded, size: 15, color: white), const SizedBox(width: 5)],
                          Flexible(
                            // (what there is to say has its own line: a long name or big text never hides it)
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(x.me ? m.t('gcall.you') : x.who.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(color: white)),
                                if (x.note != null) Text(x.note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(color: white.withValues(alpha: .8), fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
