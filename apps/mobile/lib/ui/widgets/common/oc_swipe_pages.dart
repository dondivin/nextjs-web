import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_dock.dart';

/// Pages side by side that slide: swipe left / right to change page, and a new [index] from outside (the dock)
/// slides there too. Every page stays alive (its scroll position and state are kept), like the main tabs of
/// WhatsApp. With reduce motion the page changes at once.
class OcSwipePages extends StatefulWidget {
  const OcSwipePages({super.key, required this.index, required this.onChanged, required this.children});

  final int index;

  /// the page swiped to
  final ValueChanged<int> onChanged;
  final List<Widget> children;


  @override
  State<OcSwipePages> createState() => _OcSwipePagesState();
}

class _OcSwipePagesState extends State<OcSwipePages> {
  late final _pages = PageController(initialPage: widget.index);

  /// the page the controller is going to (a tap on the dock), so the pages passed on the way don't count as swipes
  int? _going;

  @override
  void didUpdateWidget(OcSwipePages old) {
    super.didUpdateWidget(old);
    if (!_pages.hasClients) return;
    final now = _pages.page?.round() ?? widget.index;
    if (widget.index == now || widget.index == _going) return;
    if (context.reduceMotion) {
      _pages.jumpToPage(widget.index);
      return;
    }
    _going = widget.index;
    _pages.animateToPage(widget.index, duration: OcDock.motion, curve: OcMotion.curve).whenComplete(() {
      if (mounted && _going == widget.index) _going = null;
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView(
        controller: _pages,
        onPageChanged: (i) {
          if (_going != null) {
            if (i == _going) _going = null;
            return;
          }
          if (i != widget.index) widget.onChanged(i);
        },
        children: [for (final c in widget.children) _KeepAlive(child: c)],
      );
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
