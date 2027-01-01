import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../widgets/common/oc_coming.dart';
import 'theme/oc_theme.dart';
import 'theme/oc_tokens.dart';

/// "Something in this form is missing or wrong": sent by `OcFormModel.submit`, heard by the form's page ([OcGoToWrong]).
class OcWrong extends ChangeNotifier {
  void show() => notifyListeners();
}

/// A part of a form that can be wrong: a field with its error, a tick box that must be ticked ([OcWrongSpot]).
mixin OcWrongPart<T extends StatefulWidget> on State<T> {
  bool get wrong;

  /// the page has come to it: a field shakes and takes the keyboard
  void pointOut() {}
}

/// Marks [child] as wrong, for what isn't a text field (`OcTextField` marks itself).
class OcWrongSpot extends StatefulWidget {
  const OcWrongSpot({super.key, required this.wrong, required this.child});

  final bool wrong;
  final Widget child;

  @override
  State<OcWrongSpot> createState() => _OcWrongSpotState();
}

class _OcWrongSpotState extends State<OcWrongSpot> with OcWrongPart {
  @override
  bool get wrong => widget.wrong;

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Around the content of a form's page: when a try fails because of a field, the page glides to the first wrong one, so
/// nobody presses a button that seems to do nothing. One that is in view already is only pointed out. At once with reduce
/// motion. `OcPage(wrong: m.wrong)` has it.
class OcGoToWrong extends StatefulWidget {
  const OcGoToWrong({super.key, required this.wrong, required this.child});

  final OcWrong wrong;
  final Widget child;

  /// how much stays free over the field (the title of its section)
  static const over = 64.0;

  @override
  State<OcGoToWrong> createState() => _OcGoToWrongState();
}

class _OcGoToWrongState extends State<OcGoToWrong> {
  @override
  void initState() {
    super.initState();
    widget.wrong.addListener(_soon);
  }

  @override
  void didUpdateWidget(OcGoToWrong old) {
    super.didUpdateWidget(old);
    if (identical(old.wrong, widget.wrong)) return;
    old.wrong.removeListener(_soon);
    widget.wrong.addListener(_soon);
  }

  @override
  void dispose() {
    widget.wrong.removeListener(_soon);
    super.dispose();
  }

  // (after the next frame: the errors are under their fields then, and what was folded is open)
  void _soon() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _go());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// the first wrong part, from the top of the page
  OcWrongPart? _first() {
    OcWrongPart? found;
    void look(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is OcWrongPart && (e.state as OcWrongPart).wrong) {
        found = e.state as OcWrongPart;
        return;
      }
      e.visitChildren(look);
    }

    context.visitChildElements(look);
    return found;
  }

  Future<void> _go() async {
    if (!mounted) return;
    final part = _first();
    if (part == null) return;
    // (it is in something that is just opening: its place is known once that is open)
    await OcComing.still(part.context);
    if (!mounted || !part.mounted) return;
    final box = part.context.findRenderObject(), list = Scrollable.maybeOf(part.context)?.position;
    if (box != null && list != null) {
      final view = RenderAbstractViewport.of(box);
      // (the page's place with the field at its top, and at its bottom: between the two, all of it is in view)
      final top = view.getOffsetToReveal(box, 0).offset, bottom = view.getOffsetToReveal(box, 1).offset;
      if (list.pixels > top - OcSpace.l || list.pixels < bottom + OcSpace.xl) {
        final to = (top - OcGoToWrong.over).clamp(list.minScrollExtent, list.maxScrollExtent);
        if (context.reduceMotion) {
          list.jumpTo(to);
        } else {
          // (a long way takes a little longer, never long)
          final far = (to - list.pixels).abs();
          await list.animateTo(to, duration: OcMotion.come + Duration(milliseconds: (far / 8).clamp(0, 320).round()), curve: Curves.easeInOutCubic);
        }
      }
    }
    if (part.mounted && part.wrong) part.pointOut();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
