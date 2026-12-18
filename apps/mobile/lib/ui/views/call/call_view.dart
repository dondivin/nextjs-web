import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/call_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'call_viewmodel.dart';

/// A call, full screen and dark (WhatsApp's way): the other person's picture (or video) behind, the name and where
/// the call stands at the top, my camera in a corner for video, and the buttons at the bottom: Decline / Accept for a
/// call ringing here; speaker, camera, flip, mute and the red end button during a call.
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
    return PopScope(
      canPop: c == null || c.phase == OcCallPhase.ended,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1512),
        body: Stack(fit: StackFit.expand, children: [
          // behind: their video, or their picture blurred big
          if (remote != null)
            remote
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
              if (remote == null) ...[
                const Spacer(),
                OcAvatar(name: who.name, gradient: who.gradient, photo: who.photo, size: 128),
                const Spacer(flex: 2),
              ] else
                const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.xl),
                child: m.incoming
                    ? Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _Round(key: const Key('call-decline'), icon: Icons.call_end_rounded, label: m.t('calls.decline'), color: p.bad, onTap: m.decline, big: true),
                        _Round(key: const Key('call-accept'), icon: m.video ? Icons.videocam_rounded : Icons.call_rounded, label: m.t('calls.accept'), color: const Color(0xFF1FA855), onTap: m.accept, big: true),
                      ])
                    : Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _Round(key: const Key('call-speaker'), icon: (c?.speaker ?? false) ? Icons.volume_up_rounded : Icons.volume_down_rounded, label: m.t('calls.speaker'), on: c?.speaker ?? false, onTap: m.speaker),
                        if (m.video) ...[
                          _Round(key: const Key('call-camera'), icon: (c?.cameraOn ?? true) ? Icons.videocam_rounded : Icons.videocam_off_rounded, label: m.t('calls.camera'), on: !(c?.cameraOn ?? true), onTap: m.camera),
                          _Round(key: const Key('call-flip'), icon: Icons.cameraswitch_rounded, label: m.t('calls.flip'), onTap: m.flip),
                        ],
                        _Round(key: const Key('call-mute'), icon: (c?.muted ?? false) ? Icons.mic_off_rounded : Icons.mic_none_rounded, label: (c?.muted ?? false) ? m.t('calls.unmute') : m.t('calls.mute'), on: c?.muted ?? false, onTap: m.mute),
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
              child: ClipRRect(borderRadius: BorderRadius.circular(18), child: mine),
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
  final VoidCallback onTap;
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
