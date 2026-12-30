import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_dock.dart';

/// Pages side by side that slide: swipe left / right to change page, and a new [index] from outside (the dock)
/// slides there too. Every page stays alive (its scroll position and state are kept), like the main tabs of
/// WhatsApp. To a page further away (Chats to Calls) it slides straight there, without the ones in between racing past.
/// With reduce motion the page changes at once.
class OcSwipePages extends StatefulWidget {
  const OcSwipePages({super.key, required this.index, required this.onChanged, required this.children, this.position});

  final int index;

  /// the page swiped to
  final ValueChanged<int> onChanged;
  final List<Widget> children;

  /// told where the pages are as a finger moves them (the page as a number, 1.5 = half way from the 2nd to the 3rd);
  /// not while the pages slide after a dock tap, where the dock moves by itself (give the same one to [OcDock.swipe])
  final ValueNotifier<double?>? position;


  @override
  State<OcSwipePages> createState() => _OcSwipePagesState();
}

class _OcSwipePagesState extends State<OcSwipePages> {
  late final _pages = PageController(initialPage: widget.index)..addListener(_moved);

  void _moved() {
    final to = widget.position;
    if (to == null || _going != null || !_pages.hasClients || !_pages.position.haveDimensions) return;
    // a jump made while the screen is being built (reduce motion) tells the dock once the frame is done
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => mounted ? _moved() : null);
      return;
    }
    to.value = _pages.page;
  }

  /// the page the controller is going to (a tap on the dock), so the pages passed on the way don't count as swipes
  int? _going;

  /// while it slides to a page further away: the page it comes from sits next to it, in the place of the one there
  (int, int)? _swap;
  int _slides = 0;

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
    final to = _going = widget.index, beside = to > now ? to - 1 : to + 1, slide = ++_slides;
    _swap = null;
    if (beside != now) {
      _swap = (now, beside);
      _pages.jumpToPage(beside);
    }
    _pages.animateToPage(widget.index, duration: OcDock.motion, curve: OcMotion.curve).whenComplete(() {
      if (mounted && slide == _slides && _swap != null) setState(() => _swap = null);
      if (mounted && _going == widget.index) {
        _going = null;
        _moved();
      }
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
            if (i == _going) {
              _going = null;
              _moved();
            }
            return;
          }
          if (i != widget.index) widget.onChanged(i);
        },
        children: [for (var i = 0; i < widget.children.length; i++) _page(_at(i))],
      );

  Widget _page(int i) => _KeepAlive(key: ValueKey(i), child: widget.children[i]);
  int _at(int i) => switch (_swap) { (final a, final b) when i == a => b, (final a, final b) when i == b => a, _ => i };
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({super.key, required this.child});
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
