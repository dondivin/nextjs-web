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

/// What went wrong ([problem]) or what has to be known, said by the page: plain words on a page; in a chat ([bubble]) and over a photo
/// or call ([night]) the small centred bubble a chat has for its own lines. No icon, no edge. A tap closes it.
class OcNoteLine extends StatelessWidget {
  const OcNoteLine(this.text, {super.key, this.problem = true, this.night = false, this.bubble = false, this.onClose, this.closeLabel});

  final String text;
  final bool problem, night, bubble;
  final VoidCallback? onClose;
  final String? closeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, small = night || bubble;
    const padding = EdgeInsets.symmetric(horizontal: 14, vertical: 8);
    final words = Text(text, textAlign: small ? TextAlign.center : TextAlign.start, style: OcType.meta.copyWith(height: 1.35, color: night ? Colors.white : problem && !bubble ? p.bad : bubble ? p.ink : p.inkSoft));
    return Semantics(
      liveRegion: true,
      container: true,
      child: OcPressable(
        onTap: onClose,
        label: closeLabel == null ? null : '$text. $closeLabel',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: OcShapes.tap),   // (easy to tap away)
          child: Align(
            alignment: small ? Alignment.center : Alignment.centerLeft,
            heightFactor: 1,
            child: night
                ? DecoratedBox(decoration: BoxDecoration(color: const Color(0xF22A2A2E), borderRadius: OcShapes.r(16)), child: Padding(padding: padding, child: words))
                : bubble
                    ? OcSurface(kind: OcSurfaceKind.card, radius: 16, padding: padding, child: words)
                    : words,
          ),
        ),
      ),
    );
  }
}
