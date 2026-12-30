import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where a picture is on the screen: its box, how its corners are cut, and the part of the screen it may be seen in (a list
/// between two bars).
typedef OcSpot = ({Rect box, BorderRadius corners, Rect view});

/// The pictures shown on a page, by id: the viewer grows out of one and goes back into one, which is [hidden] meanwhile.
class OcMediaSpots {
  final _at = <String, _OcMediaSpotState>{};

  /// the one the viewer has now
  final hidden = ValueNotifier<String?>(null);

  /// null: it isn't on the screen (scrolled away, or not built)
  OcSpot? find(String id) {
    final s = _at[id], box = s != null && s.mounted ? s.context.findRenderObject() : null;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final at = box.localToGlobal(Offset.zero) & box.size;
    final port = RenderAbstractViewport.maybeOf(box);
    final view = port is RenderBox && (port as RenderBox).hasSize ? (port as RenderBox).localToGlobal(Offset.zero) & (port as RenderBox).size : Rect.largest;
    if (!at.overlaps(view)) return null;
    return (box: at, corners: s!.widget.corners, view: view);
  }
}

/// A picture that can be opened in the viewer.
class OcMediaSpot extends StatefulWidget {
  const OcMediaSpot({super.key, required this.spots, required this.id, required this.child, this.corners = BorderRadius.zero});

  final OcMediaSpots spots;
  final String id;
  final BorderRadius corners;
  final Widget child;

  @override
  State<OcMediaSpot> createState() => _OcMediaSpotState();
}

class _OcMediaSpotState extends State<OcMediaSpot> {
  @override
  void initState() {
    super.initState();
    widget.spots._at[widget.id] = this;
  }

  @override
  void didUpdateWidget(OcMediaSpot old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id || old.spots != widget.spots) {
      if (old.spots._at[old.id] == this) old.spots._at.remove(old.id);
      widget.spots._at[widget.id] = this;
    }
  }

  @override
  void dispose() {
    if (widget.spots._at[widget.id] == this) widget.spots._at.remove(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
        valueListenable: widget.spots.hidden,
        child: widget.child,
        builder: (context, id, child) => Opacity(opacity: id == widget.id ? 0 : 1, child: child),
      );
}
