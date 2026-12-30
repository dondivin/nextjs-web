import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app.locator.dart';
import '../../../services/config_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_edit_motion.dart';
import 'oc_pressable.dart';

/// Makes a page able to say something in a line of its own ([PageNoteService]): the line shows where the page puts its
/// [OcPageNoteSlot]. `OcPage` has both already; a page with its own frame adds them. [say]: a page that shows it its own
/// way (a chat, over the message box).
class OcPageNotes extends StatefulWidget {
  const OcPageNotes({super.key, required this.child, this.say, this.id});

  final Widget child;
  final void Function(String text)? say;
  final String? id;

  /// a line that goes by itself is there this long
  static const stay = Duration(seconds: 8);

  @override
  State<OcPageNotes> createState() => _OcPageNotesState();
}

typedef _Note = ({String text, bool problem, int turn});

class _OcPageNotesState extends State<OcPageNotes> {
  // (a widget drawn alone, without the app's services, just never says anything)
  final _notes = locator.isRegistered<PageNoteService>() ? locator<PageNoteService>() : null;
  late final _place = OcNotePlace(id: widget.id, onScreen: () => mounted && (_route?.isCurrent ?? true), say: _say, clear: _clear);
  ModalRoute<Object?>? _route;
  Timer? _timer;
  _Note? _note;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _notes?.enter(_place);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);   // (called again when what covered this page closes)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_place.onScreen()) _notes?.arrived(_place);
    });
  }

  void _say(String text, {required bool problem, required bool stays}) {
    if (!mounted) return;
    if (widget.say case final own?) return own(text);
    _timer?.cancel();
    _timer = stays ? null : Timer(OcPageNotes.stay, _clear);
    setState(() => _note = (text: text, problem: problem, turn: ++_turn));
  }

  void _clear() {
    _timer?.cancel();
    if (mounted && _note != null) setState(() => _note = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _notes?.leave(_place);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Scope(note: _note, close: _clear, child: widget.child);
}

class _Scope extends InheritedWidget {
  const _Scope({required this.note, required this.close, required super.child});
  final _Note? note;
  final VoidCallback close;

  @override
  bool updateShouldNotify(_Scope old) => old.note != note;
}

/// Where the page's line shows: part of the page (what is under it makes room), nothing when there is nothing to say.
class OcPageNoteSlot extends StatelessWidget {
  const OcPageNoteSlot({super.key, this.padding = const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, OcSpace.s), this.night = false});

  final EdgeInsets padding;

  /// on a black screen (photos, stories, calls)
  final bool night;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_Scope>(), note = scope?.note;
    return OcSwap(
      child: note == null
          ? null
          : Padding(
              key: ValueKey(note.turn),
              padding: padding,
              child: OcNoteLine(
                note.text,
                problem: note.problem,
                night: night,
                onClose: scope!.close,
                closeLabel: locator.isRegistered<ConfigService>() ? locator<ConfigService>().t('md.close') : null,
              ),
            ),
    );
  }
}

/// A line of the page: what went wrong ([problem]) or what has to be known. A tap closes it.
class OcNoteLine extends StatelessWidget {
  const OcNoteLine(this.text, {super.key, this.problem = true, this.night = false, this.onClose, this.closeLabel});

  final String text;
  final bool problem, night;
  final VoidCallback? onClose;
  final String? closeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    const padding = EdgeInsets.fromLTRB(14, 12, 14, 12);
    final row = Row(children: [
      Icon(problem ? Icons.error_outline_rounded : Icons.info_outline_rounded, size: 20, color: night ? (problem ? const Color(0xFFFF8A80) : Colors.white) : (problem ? p.bad : p.action)),
      const SizedBox(width: OcSpace.s),
      Expanded(child: Text(text, style: OcType.meta.copyWith(color: night ? Colors.white : p.ink))),
      const SizedBox(width: OcSpace.s),
      Icon(Icons.close_rounded, size: 18, color: night ? Colors.white70 : p.inkSoft),
    ]);
    return Semantics(
      liveRegion: true,
      container: true,
      child: OcPressable(
        onTap: onClose,
        label: closeLabel == null ? null : '$text. $closeLabel',
        child: night
            ? DecoratedBox(decoration: BoxDecoration(color: const Color(0xF22A2A2E), borderRadius: OcShapes.r(18)), child: Padding(padding: padding, child: row))
            : OcSurface(kind: OcSurfaceKind.card, radius: 18, padding: padding, child: row),
      ),
    );
  }
}
