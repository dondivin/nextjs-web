import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/call_engine.dart';
import '../../../services/call_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'call_viewmodel.dart';

/// A call, full screen and dark (WhatsApp's way): the other person's picture (or video) behind, the name and where
/// the call stands at the top, my camera in a corner for video, and the buttons at the bottom: Decline / Accept for a
/// call ringing here; during a call: audio (speaker, or a choice once a headset is there), camera (or "Video" to turn a
/// voice call into video), mute, share screen and the red end button; flip on my own picture.
class CallView extends StackedView<CallViewModel> {
  const CallView({super.key});

  @override
  void onViewModelReady(CallViewModel viewModel) => viewModel.start();

  @override
  Widget builder(BuildContext context, CallViewModel m, Widget? child) {
    final p = context.oc;
    final c = m.call;
    final who = m.who;
    const white = Colors.white;
    final dim = Colors.white.withValues(alpha: .72);
    final remote = m.remoteVideo ? m.remoteView() : null;
    final mine = m.localView();
    // in the small window over other apps: their picture (or their photo and the time), nothing to tap
    if (m.small) {
      return Scaffold(
        backgroundColor: const Color(0xFF0E1512),
        body: remote ??
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                OcAvatar(name: who.name, gradient: who.gradient, photo: who.photo, size: 56),
                const SizedBox(height: 8),
                Text(m.status, style: OcType.meta.copyWith(color: white, fontFeatures: const [FontFeature.tabularFigures()])),
              ]),
            ),
      );
    }
    return PopScope(
      canPop: c == null || c.phase == OcCallPhase.ended,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1512),
        body: Stack(fit: StackFit.expand, children: [
          // behind: their video, or their picture blurred big
          if (remote != null)
            ColoredBox(color: Colors.black, child: remote)
          else ...[
            Center(child: Transform.scale(scale: 3.2, child: OcAvatar(name: who.name, gradient: who.gradient, photo: who.photo, size: 160))),
            BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40), child: ColoredBox(color: Colors.black.withValues(alpha: .45))),
          ],
          SafeArea(
            child: Column(children: [
              const SizedBox(height: OcSpace.l),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.lock_outline_rounded, size: 14, color: dim),
                const SizedBox(width: 6),
                Text(m.t('calls.encrypted'), style: OcType.meta.copyWith(color: dim)),
              ]),
              const SizedBox(height: OcSpace.m),
              Text(who.name, key: const Key('call-name'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.title.copyWith(color: white, fontSize: 28)),
              const SizedBox(height: 6),
              Text(m.status, key: const Key('call-status'), style: OcType.body.copyWith(color: dim, fontFeatures: const [FontFeature.tabularFigures()])),
              // a weak link: said quietly, like WhatsApp (it goes when the link is fine again)
              AnimatedSwitcher(
                duration: OcMotion.swap,
                child: m.poor
                    ? Padding(
                        key: const Key('call-poor'),
                        padding: const EdgeInsets.only(top: OcSpace.s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), borderRadius: BorderRadius.circular(20)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.signal_cellular_alt_1_bar_rounded, size: 16, color: Color(0xFFFFC857)),
                            const SizedBox(width: 6),
                            Text(m.t('calls.poor'), style: OcType.meta.copyWith(color: white)),
                          ]),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              // what the screen is about now: my shared screen (tap to stop), theirs, their camera off
              if (m.sharing)
                _Pill(key: const Key('call-sharing'), icon: Icons.fiber_manual_record_rounded, iconColor: const Color(0xFFFF5A5A), text: m.t('calls.sharing'), action: m.t('calls.shareStop'), onTap: m.share)
              else if (m.theyShare)
                _Pill(key: const Key('call-they-share'), icon: Icons.screen_share_outlined, text: m.t('calls.theyShare', {'name': who.name.split(' ').first}))
              else if (m.theirCameraOff)
                _Pill(key: const Key('call-their-camera-off'), icon: Icons.videocam_off_rounded, text: m.t('calls.theirCameraOff')),
              if (remote == null) ...[
                const Spacer(),
                OcAvatar(name: who.name, gradient: who.gradient, photo: who.photo, size: 128),
                const Spacer(flex: 2),
              ] else
                const Spacer(),
              // they turned their camera on in our voice call
              if (m.videoAsked)
                Padding(
                  key: const Key('call-video-asked'),
                  padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.l),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.m, OcSpace.m),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: .55), borderRadius: BorderRadius.circular(20)),
                    // (the words above, the two answers under them: long names and languages still fit)
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        const Icon(Icons.videocam_rounded, color: white, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(m.t('calls.videoAsked', {'name': who.name.split(' ').first}), style: OcType.body.copyWith(color: white))),
                      ]),
                      const SizedBox(height: OcSpace.s),
                      Wrap(alignment: WrapAlignment.end, spacing: OcSpace.s, children: [
                        TextButton(key: const Key('call-video-not-now'), onPressed: m.notNowVideo, child: Text(m.t('calls.notNow'), style: OcType.label.copyWith(color: dim))),
                        FilledButton(
                          key: const Key('call-video-mine'),
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1FA855)),
                          onPressed: m.turnOnVideo,
                          child: Text(m.t('calls.videoMine')),
                        ),
                      ]),
                    ]),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.xl),
                child: m.incoming
                    ? Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _Round(key: const Key('call-decline'), icon: Icons.call_end_rounded, label: m.t('calls.decline'), color: p.bad, onTap: m.decline, big: true),
                        _Round(key: const Key('call-accept'), icon: m.video ? Icons.videocam_rounded : Icons.call_rounded, label: m.t('calls.accept'), color: const Color(0xFF1FA855), onTap: m.accept, big: true),
                      ])
                    : Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _Round(
                          key: const Key('call-speaker'),
                          icon: m.audioChoice ? CallViewModel.audioIcon(m.audioKind) : ((c?.speaker ?? false) ? Icons.volume_up_rounded : Icons.volume_down_rounded),
                          label: m.audioLabel,
                          on: m.audioKind != OcAudioKind.earpiece,
                          onTap: m.audio,
                        ),
                        if (m.video)
                          _Round(key: const Key('call-camera'), icon: (c?.cameraOn ?? true) ? Icons.videocam_rounded : Icons.videocam_off_rounded, label: m.t('calls.camera'), on: !(c?.cameraOn ?? true), onTap: m.camera)
                        else
                          _Round(key: const Key('call-video'), icon: Icons.videocam_outlined, label: m.t('calls.video'), onTap: m.active ? m.turnOnVideo : null),
                        _Round(key: const Key('call-mute'), icon: (c?.muted ?? false) ? Icons.mic_off_rounded : Icons.mic_none_rounded, label: (c?.muted ?? false) ? m.t('calls.unmute') : m.t('calls.mute'), on: c?.muted ?? false, onTap: m.mute),
                        _Round(
                          key: const Key('call-share'),
                          icon: m.sharing ? Icons.stop_screen_share_outlined : Icons.screen_share_outlined,
                          label: m.sharing ? m.t('calls.sharingShort') : m.t('calls.share'),
                          on: m.sharing,
                          onTap: m.active ? m.share : null,
                        ),
                        _Round(key: const Key('call-end'), icon: Icons.call_end_rounded, label: m.t('calls.end'), color: p.bad, onTap: m.hangUp),
                      ]),
              ),
            ]),
          ),
          // my camera, small in a corner
          if (mine != null)
            Positioned(
              top: MediaQuery.paddingOf(context).top + OcSpace.l,
              right: OcSpace.m,
              width: 104,
              height: 148,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(fit: StackFit.expand, children: [
                  mine,
                  // flip my camera: on my own picture, as other apps do
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: OcPressable(
                      key: const Key('call-flip'),
                      onTap: m.flip,
                      label: m.t('calls.flip'),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), shape: BoxShape.circle),
                        child: const Icon(Icons.cameraswitch_rounded, color: white, size: 18),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  CallViewModel viewModelBuilder(BuildContext context) => CallViewModel();
}

/// A round call button with its name under it. [on]: switched on (light fill); [color]: end / accept.
class _Round extends StatelessWidget {
  const _Round({super.key, required this.icon, required this.label, required this.onTap, this.color, this.on = false, this.big = false});

  final IconData icon;
  final String label;

  /// null: not yet (before the call is under way), shown dimmed
  final VoidCallback? onTap;
  final Color? color;
  final bool on, big;

  @override
  Widget build(BuildContext context) {
    final size = big ? 72.0 : 58.0;
    final fill = color ?? (on ? Colors.white : Colors.white.withValues(alpha: .16));
    final ink = color != null ? Colors.white : (on ? const Color(0xFF0E1512) : Colors.white);
    return OcPressable(
      onTap: onTap,
      label: label,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedContainer(
          duration: OcMotion.swap,
          width: size,
          height: size,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: Icon(icon, color: ink, size: big ? 32 : 26),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(child: Text(label, style: OcType.meta.copyWith(color: Colors.white.withValues(alpha: .85), fontSize: 12.5))),
      ]),
    );
  }
}

/// A quiet line over the call: an icon, what is happening, and maybe what to do about it ("Stop").
class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.icon, required this.text, this.iconColor, this.action, this.onTap});

  final IconData icon;
  final String text;
  final Color? iconColor;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: .5), borderRadius: BorderRadius.circular(22)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: iconColor ?? white),
        const SizedBox(width: 8),
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: white))),
        if (action != null) ...[
          const SizedBox(width: 10),
          Text(action!, style: OcType.label.copyWith(color: const Color(0xFFFF8A8A), fontWeight: FontWeight.w700)),
        ],
      ]),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, 0),
      child: onTap == null ? pill : OcPressable(onTap: onTap, label: action == null ? text : '$text, $action', child: pill),
    );
  }
}

