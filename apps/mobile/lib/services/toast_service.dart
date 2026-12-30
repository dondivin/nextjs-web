import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked_services/stacked_services.dart';

import '../ui/common/theme/oc_theme.dart';
import '../ui/common/theme/oc_tokens.dart';
import '../ui/widgets/common/oc_toast.dart';

/// A chat on the screen: [onScreen] while nothing covers it, and where [say] writes what has to be known.
typedef OcToastPlace = ({bool Function() onScreen, void Function(String text) say});

/// Short messages over the screen (G2 toasts). View models call [show]; one toast at a time (a new one replaces it).
/// **Never over a chat** (owner's rule): there a confirmation says nothing (the chat shows what happened) and a problem is
/// a line over the message box, whichever part of the app says it (a call, a forward, a share).
class ToastService {
  static const stay = Duration(seconds: 4);

  OverlayEntry? _entry;
  Timer? _timer;

  /// the last message shown (tests read it)
  String? last;

  final _chats = <OcToastPlace>[];
  void enterChat(OcToastPlace c) => _chats.add(c);
  void leaveChat(OcToastPlace c) => _chats.remove(c);

  /// [leaving]: said as the app leaves the screen (signed out): it stays over the next one, also from a chat
  void show(String message, {OcToastKind kind = OcToastKind.info, String? action, VoidCallback? onAction, bool leaving = false}) {
    last = message;
    if (!leaving) {
      for (final c in _chats.reversed) {
        if (!c.onScreen()) continue;
        hide();
        if (kind != OcToastKind.ok) c.say(message);
        return;
      }
    }
    final overlay = StackedService.navigatorKey?.currentState?.overlay;
    if (overlay == null) return;
    hide();
    final key = GlobalKey<_SlideState>();
    _entry = OverlayEntry(
      builder: (context) => Positioned(
        left: OcSpace.l,
        right: OcSpace.l,
        top: MediaQuery.paddingOf(context).top + OcSpace.s,
        child: _Slide(
          key: key,
          child: Material(
            type: MaterialType.transparency,
            // a tap closes it (it may cover the header)
            child: GestureDetector(
              onTap: hide,
              child: OcToast(
              message: message,
              kind: kind,
              action: action,
              onAction: onAction == null
                  ? null
                  : () {
                      hide();
                      onAction();
                    },
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
    _timer = Timer(stay, () async {
      await key.currentState?.leave();
      hide();
    });
  }

  void hide() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _Slide extends StatefulWidget {
  const _Slide({super.key, required this.child});
  final Widget child;

  @override
  State<_Slide> createState() => _SlideState();
}

class _SlideState extends State<_Slide> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: OcMotion.sheet);

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  Future<void> leave() async {
    if (mounted) await _c.reverse();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    final a = CurvedAnimation(parent: _c, curve: OcMotion.curve);
    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0, -.6), end: Offset.zero).animate(a), child: widget.child),
    );
  }
}
