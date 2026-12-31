import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../models/photo_edit.dart';
import '../../../services/config_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../views/emoji_tray/emoji_tray.dart';
import 'oc_edit_motion.dart';
import 'oc_edit_picture.dart';
import 'oc_page_note.dart';
import 'oc_pressable.dart';
import 'oc_sticker.dart';
import 'oc_video_trim.dart';

/// The pictures that can be stuck on a photo besides emoji: mine (hold one to remove it), then the team's.
typedef OcEditSticker = ({String url, String label, VoidCallback? onHold});

/// The editor of a photo or a video, full screen and dark, like WhatsApp's: the photo editor of the chats and the story editor
/// are this, each with its own [bottom] bar.
///  - The picture keeps its place whatever opens: bars, trays and the keyboard come over it.
///  - Text is typed on the picture; a tap on it changes it. The pen draws where the finger goes.
///  - One finger moves what it touches; two fingers, anywhere, make it bigger or smaller and turn it. Dropped on the bin it goes.
class OcMediaEditor extends StatefulWidget {
  const OcMediaEditor({
    super.key,
    required this.board,
    required this.base,
    required this.bottom,
    required this.onClose,
    this.onCrop,
    this.stickers = const [],
    this.onMakeSticker,
    this.onStickers,
    this.busy = false,
    this.strip,
    this.under = 84,
  });

  final OcEditBoard board;

  /// the whole photo or video (stretched over its shape); null: it is still being read
  final Widget? base;
  final Widget bottom;

  /// leaves the editor (asked first when something would be lost)
  final VoidCallback onClose;

  /// opens the crop page; [room]: where the picture is on this one
  final void Function(Rect room)? onCrop;

  final List<OcEditSticker> stickers;
  final VoidCallback? onMakeSticker, onStickers;

  /// on its way: nothing more is put on it
  final bool busy;

  /// a video: what is kept of it ([OcVideoTrim]), under the buttons at the top
  final Widget? strip;

  /// the height of [bottom]: the picture stays over it (the bar grows over the picture when a longer caption is typed)
  final double under;
  static const top = 60.0, _stripRoom = OcVideoTrim.height + 20;

  /// where the picture may be on a screen like this one
  Rect roomOf(BuildContext context) {
    final size = MediaQuery.sizeOf(context), safe = MediaQuery.viewPaddingOf(context);
    final from = safe.top + top + (strip == null ? 0 : _stripRoom);
    return Rect.fromLTRB(0, from, size.width, math.max(from + 80, size.height - safe.bottom - under));
  }

  @override
  State<OcMediaEditor> createState() => _OcMediaEditorState();
}

enum _Tool { none, draw, text, stickers }

class _OcMediaEditorState extends State<OcMediaEditor> {
  _Tool _tool = _Tool.none;
  Color _pen = ocEditColors[2].$1;
  OcTextLayer? _typing;
  final _keys = <OcPlaced, GlobalKey>{};
  bool _leaves = false;

  OcEditBoard get b => widget.board;
  String t(String k) => locator<ConfigService>().t(k);

  // ---- fingers ------------------------------------------------------------------------------------------------
  // Read as they are, not through gestures: those wait until a finger has gone 18 to 36 points, and only see fingers that
  // are on the thing itself; two fingers on a small word never are.
  final _fingers = <int, Offset>{};
  OcEditPlace? _place;
  OcPlaced? _held, _last;
  OcStroke? _stroke;
  bool _moves = false, _overBin = false, _ignored = false;

  // (where it all was when a finger came or went)
  Offset _mid0 = Offset.zero, _at0 = Offset.zero;
  double _span0 = 1, _angle0 = 0, _scale0 = 1, _turn0 = 0;
  bool _turns = false;

  Offset get _mid => _fingers.values.reduce((a, b) => a + b) / _fingers.length.toDouble();
  Offset get _across {
    final p = _fingers.values.take(2).toList();
    return p[1] - p[0];
  }

  /// the topmost thing under [p]; small ones are easier to hit than they look
  OcPlaced? _under(Offset p) {
    final place = _place;
    if (place == null) return null;
    for (final l in b.items.reversed) {
      final size = _keys[l]?.currentContext?.size;
      if (size == null) continue;
      final d = p - place.toScreen(l.at), a = -(l.turn + place.turned);
      final x = d.dx * math.cos(a) - d.dy * math.sin(a), y = d.dx * math.sin(a) + d.dy * math.cos(a);
      if (x.abs() <= math.max(24, size.width * l.scale / 2 + 8) && y.abs() <= math.max(24, size.height * l.scale / 2 + 8)) return l;
    }
    return null;
  }

  OcPlaced? _nearest(Offset p) {
    final place = _place;
    if (place == null || b.items.isEmpty) return null;
    if (_last != null && b.items.contains(_last)) return _last;
    return b.items.reduce((x, y) => (place.toScreen(x.at) - p).distance <= (place.toScreen(y.at) - p).distance ? x : y);
  }

  void _from() {
    final l = _held;
    if (_fingers.isEmpty || l == null) return;
    _mid0 = _mid;
    _at0 = _place!.toScreen(l.at);
    _scale0 = l.scale;
    _turn0 = l.turn;
    _turns = false;
    if (_fingers.length > 1) {
      _span0 = math.max(_across.distance, 1);
      _angle0 = _across.direction;
    }
  }

  void _down(PointerDownEvent e) {
    if (widget.busy || b.still || b.away) return;
    // (the keyboard is up for the caption: a tap on the picture closes it, and only that)
    if (_fingers.isEmpty && MediaQuery.viewInsetsOf(context).bottom > 0) {
      FocusManager.instance.primaryFocus?.unfocus();
      _ignored = true;
    }
    if (_ignored) {
      _fingers[e.pointer] = e.localPosition;
      return;
    }
    if (_tool == _Tool.draw) {
      if (_fingers.isNotEmpty) return;
      _fingers[e.pointer] = e.localPosition;
      final p = _place!;
      b.draw(_stroke = OcStroke(color: _pen, width: .014 * p.shown.width / p.whole.width)..points.add(p.toPicture(e.localPosition)));
      setState(() => _moves = true);
      return;
    }
    if (_tool != _Tool.none || _fingers.length > 1) return;
    _fingers[e.pointer] = e.localPosition;
    _held ??= _under(e.localPosition);
    if (_held == null && _fingers.length == 2) _held = _nearest(_mid);
    _from();
  }

  void _move(PointerMoveEvent e) {
    if (!_fingers.containsKey(e.pointer)) return;
    _fingers[e.pointer] = e.localPosition;
    if (_ignored) return;
    final stroke = _stroke, place = _place!;
    if (stroke != null) {
      stroke.points.add(place.toPicture(e.localPosition));
      return b.changed();
    }
    final l = _held;
    if (l == null) return;
    if (!_moves) {
      if ((_mid - _mid0).distance < 6 && (_fingers.length < 2 || (_across.distance - _span0).abs() < 4)) return;
      _from();   // (from here: no jump)
      b.raise(l);
      setState(() => _moves = true);
      return;
    }
    if (_fingers.length > 1) {
      // (never smaller than a finger can find again, never bigger than a few screens)
      final one = place.shown.width / place.whole.width;
      l.scale = (_scale0 * _across.distance / _span0).clamp(.3 * one, 8 * one);
      // (it turns only when it is meant: two fingers never move quite straight)
      var by = _across.direction - _angle0;
      by = math.atan2(math.sin(by), math.cos(by));
      if (!_turns && by.abs() > .16) {
        _turns = true;
        _angle0 += by;
        by = 0;
      }
      if (_turns) {
        final was = l.turn, to = _turn0 + by, seen = to + place.turned;
        final straight = (seen / (math.pi / 2)).roundToDouble() * (math.pi / 2);
        l.turn = (seen - straight).abs() < .07 ? straight - place.turned : to;
        if (l.turn != was && l.turn != to) HapticFeedback.selectionClick();
      }
    }
    final at = place.toPicture(_at0 + _mid - _mid0);
    // (its middle stays on what is shown of the picture)
    final screen = place.toScreen(at), s = place.shown;
    l.at = place.toPicture(Offset(screen.dx.clamp(s.left, s.right), screen.dy.clamp(s.top, s.bottom)));
    final over = _fingers.length == 1 && (_mid - _bin).distance < 60;
    if (over != _overBin) {
      if (over) HapticFeedback.mediumImpact();
      setState(() => _overBin = over);
    }
    b.changed();
  }

  void _up(PointerEvent e) {
    if (_fingers.remove(e.pointer) == null) return;
    if (_fingers.isNotEmpty) return _from();
    if (_ignored) {
      _ignored = false;
      return;
    }
    final l = _held;
    if (l != null) {
      _last = l;
      if (_overBin) {
        b.remove(l);
      } else if (!_moves && l is OcTextLayer && e is PointerUpEvent) {
        _startText(l);
      }
    }
    setState(() {
      _held = _stroke = null;
      _moves = _overBin = false;
    });
  }

  Offset get _bin {
    final s = MediaQuery.sizeOf(context);
    return Offset(s.width / 2, s.height - MediaQuery.viewPaddingOf(context).bottom - 60);
  }

  // ---- tools --------------------------------------------------------------------------------------------------

  void _use(_Tool tool) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (tool == _Tool.stickers) widget.onStickers?.call();
    setState(() => _tool = tool);
  }

  void _startText([OcTextLayer? l]) {
    _typing = l ?? OcTextLayer(color: Colors.white);
    _use(_Tool.text);
  }

  void _textDone() {
    final l = _typing;
    if (l != null) {
      l.text = l.text.trim();
      final on = b.items.contains(l);
      if (l.text.isEmpty) {
        if (on) b.remove(l);
      } else if (!on) {
        _put(l);
      } else {
        b.changed();
      }
    }
    _typing = null;
    _use(_Tool.none);
  }

  void _put(OcPlaced l) {
    final f = _place!.fresh;
    l
      ..at = f.at
      ..scale = f.scale
      ..turn = f.turn;
    b.add(l);
    _last = l;
  }

  void _stick(OcPlaced l) {
    _put(l);
    _use(_Tool.none);
  }

  void _crop() {
    FocusManager.instance.primaryFocus?.unfocus();
    b.setAway(true);
    widget.onCrop!(widget.roomOf(context));
  }

  Future<void> _close() async {
    if (_leaves) return;
    if (b.edited && !widget.busy) {
      final sure = await ocAskLeave(context);
      if (!sure || !mounted) return;
    }
    _leaves = true;
    widget.onClose();
  }

  // ---- the screen ---------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final base = widget.base, room = widget.roomOf(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        switch (_tool) {
          case _Tool.none:
            _close();
          case _Tool.text:
            _textDone();
          case _Tool.draw || _Tool.stickers:
            _use(_Tool.none);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Material(
        color: Colors.black,
        child: ListenableBuilder(
          listenable: b,
          builder: (context, _) {
            final place = _place = OcEditPlace.within(room, picture: b.size, crop: b.crop);
            final idle = _tool == _Tool.none && !_moves;
            return Stack(children: [
              Positioned.fill(
                child: Listener(
                  key: const Key('editor-pad'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: _up,
                ),
              ),
              if (base != null)
                Positioned.fromRect(
                  rect: place.shown,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: b.away ? 0 : 1,
                      child: OcEditPicture(board: b, base: base, keys: _keys, hidden: _typing, overBin: _overBin ? _held : null),
                    ),
                  ),
                ),
              // each comes and goes from its own side; what they cover is never moved
              _layer(top: true, key: 'top', idle ? _tools() : _tool == _Tool.draw ? _pens() : null),
              _layer(top: true, key: 'strip', idle && !widget.busy && widget.strip != null ? _bar('trim', [Expanded(child: widget.strip!)], under: OcMediaEditor.top) : null),
              _layer(bottom: true, key: 'bottom', idle ? KeyedSubtree(key: const ValueKey('bar'), child: OcOverKeyboard(child: widget.bottom)) : null),
              _layer(bottom: true, key: 'bin', _moves && _tool == _Tool.none && _held != null ? _binHere() : null),
              _layer(top: true, bottom: true, key: 'text', _tool == _Tool.text && _typing != null ? OcTextEntry(layer: _typing!, width: place.shown.width, onDone: _textDone) : null),
              _layer(top: true, bottom: true, key: 'stickers', _tool == _Tool.stickers ? _stickers() : null),
            ]);
          },
        ),
        ),
      ),
    );
  }

  /// something over the picture: a bar at the [top] or the [bottom], or (both) all over it
  Widget _layer(Widget? child, {required String key, bool top = false, bool bottom = false}) {
    final all = top && bottom;
    return Positioned(
      key: ValueKey(key),
      left: 0,
      right: 0,
      top: top ? 0 : null,
      bottom: bottom ? 0 : null,
      child: OcSwap(resize: false, expand: all, from: all ? Offset.zero : Offset(0, top ? -.35 : .35), child: child),
    );
  }

  Widget _bar(String key, List<Widget> children, {double under = 0}) => KeyedSubtree(
        key: ValueKey(key),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s + under, OcSpace.m, 0),
            child: Row(children: children),
          ),
        ),
      );

  Widget _undo() => OcEditButton(key: const Key('editor-undo'), label: t('app.edit.undo'), icon: Icons.undo_rounded, onTap: b.canUndo ? b.undo : null);

  Widget _tools() {
    Widget tool(String key, String label, IconData icon, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(left: OcSpace.s),
          child: OcEditButton(key: Key('editor-$key'), label: t(label), icon: icon, onTap: onTap),
        );
    return _bar('tools', [
      OcEditButton(key: const Key('editor-close'), label: t('md.close'), icon: Icons.close_rounded, onTap: _close),
      const Spacer(),
      // (on its way: nothing more is put on it)
      if (widget.busy || widget.base == null)
        const SizedBox(height: 44)
      else ...[
        OcSwap.grow(child: b.canUndo ? _undo() : null),
        if (widget.onCrop != null) tool('crop', 'app.edit.crop', Icons.crop_rotate_rounded, _crop),
        tool('stickers', 'app.edit.stickers', Icons.emoji_emotions_outlined, () => _use(_Tool.stickers)),
        tool('text', 'app.edit.text', Icons.title_rounded, _startText),
        tool('draw', 'app.edit.draw', Icons.edit_outlined, () => _use(_Tool.draw)),
      ],
    ]);
  }

  /// drawing: undo, the colours, done
  Widget _pens() => IgnorePointer(
        key: const ValueKey('pens'),
        ignoring: _moves,
        child: AnimatedOpacity(
          key: const Key('editor-pens'),
          opacity: _moves ? 0 : 1,   // (out of the way while the finger draws)
          duration: context.motion(OcMotion.swap),
          child: _bar('pens-row', [
            _undo(),
            Expanded(child: OcColorDots(selected: _pen, onPick: (c) => setState(() => _pen = c), t: t)),
            OcEditDone(key: const Key('editor-draw-done'), onTap: () => _use(_Tool.none)),
          ]),
        ),
      );

  /// while something is moved: drop it here and it goes
  Widget _binHere() => IgnorePointer(
        key: const ValueKey('bin'),
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom + 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedScale(
              scale: _overBin ? 1.25 : 1,
              duration: context.motion(OcMotion.swap),
              curve: OcMotion.curve,
              child: AnimatedContainer(
                key: const Key('editor-bin'),
                duration: context.motion(OcMotion.swap),
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: _overBin ? const Color(0xFFE5484D) : Colors.black54, shape: BoxShape.circle, border: Border.all(color: Colors.white54)),
                child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
              ),
            ),
            const SizedBox(height: OcSpace.xs),
            Text(t('stories.dropToRemove'), style: OcType.meta.copyWith(color: Colors.white)),
          ]),
        ),
      );

  /// what to stick on it: my stickers and the team's in a row, under them every emoji
  Widget _stickers() {
    final own = widget.stickers.isNotEmpty || widget.onMakeSticker != null;
    return KeyedSubtree(
      key: const ValueKey('stickers'),
      child: ColoredBox(
        color: Colors.black.withValues(alpha: .86),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.xs, 0),
              child: Row(children: [
                Expanded(child: Text(t('app.edit.stickers'), style: OcType.heading.copyWith(color: Colors.white))),
                IconButton(tooltip: t('md.close'), onPressed: () => _use(_Tool.none), icon: const Icon(Icons.close_rounded, color: Colors.white)),
              ]),
            ),
            if (own)
              SizedBox(
                key: const Key('sticker-tray'),
                height: 88,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: OcSpace.s), children: [
                  if (widget.onMakeSticker != null)
                    Padding(
                      padding: const EdgeInsets.only(right: OcSpace.s),
                      child: OcPressable(
                        key: const Key('sticker-make'),
                        onTap: widget.onMakeSticker,
                        label: t('app.edit.makeSticker'),
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(border: Border.all(color: Colors.white38), borderRadius: OcShapes.r(16)),
                          child: const Icon(Icons.add_rounded, color: Colors.white),
                        ),
                      ),
                    ),
                  for (final s in widget.stickers)
                    Padding(
                      padding: const EdgeInsets.only(right: OcSpace.s),
                      child: OcStickerTile(url: s.url, label: s.label, onTap: () => _stick(OcStickerLayer(url: s.url)), onLongPress: s.onHold, dark: true),
                    ),
                ]),
              ),
            const OcPageNoteSlot(night: true),
            // (the same tray as in the chat, in its night colours over the dark picture)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: math.max(0, MediaQuery.viewInsetsOf(context).bottom - MediaQuery.viewPaddingOf(context).bottom)),
                child: Theme(
                  data: OcTheme.nightOf(context),
                  child: Material(type: MaterialType.transparency, child: EmojiTray(onPick: (e) => _stick(OcEmojiLayer(emoji: e)))),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The bar at the bottom goes up with the keyboard, over the picture.
class OcOverKeyboard extends StatelessWidget {
  const OcOverKeyboard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keys = MediaQuery.viewInsetsOf(context).bottom, safe = MediaQuery.viewPaddingOf(context).bottom;
    return ColoredBox(
      color: keys > 0 ? Colors.black87 : Colors.transparent,
      child: Padding(padding: EdgeInsets.only(bottom: math.max(keys, safe)), child: child),
    );
  }
}

/// A round button of the editors, on the dark over a picture.
class OcEditButton extends StatelessWidget {
  const OcEditButton({super.key, required this.label, this.icon, this.child, required this.onTap});
  final String label;
  final IconData? icon;
  final Widget? child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: OcPressable(
          onTap: onTap,
          label: label,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0x4D3C3C3C), shape: BoxShape.circle),
            child: ExcludeSemantics(child: child ?? Icon(icon, color: Colors.white, size: 23)),
          ),
        ),
      );
}

/// "Done" of the editors' tools.
class OcEditDone extends StatelessWidget {
  const OcEditDone({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(minimumSize: const Size(56, 44)),
        child: Text(locator<ConfigService>().t('stories.done'), style: OcType.button.copyWith(color: Colors.white)),
      );
}

/// "Discard this?": before leaving an editor with something on the picture.
Future<bool> ocAskLeave(BuildContext context) async {
  final c = locator<ConfigService>();
  final r = await locator<DialogService>().showCustomDialog(
    variant: DialogType.confirm,
    title: c.t('app.edit.leave'),
    description: c.t('app.edit.leaveText'),
    mainButtonTitle: c.t('app.edit.leaveYes'),
    secondaryButtonTitle: c.t('app.edit.leaveNo'),
    data: true,
  );
  return r?.confirmed == true;
}

/// Typing a text on the picture: the rest darkens, the words are in the middle as they will look; over them the font and the
/// coloured box, right above the keyboard the colours.
class OcTextEntry extends StatefulWidget {
  const OcTextEntry({super.key, required this.layer, required this.width, required this.onDone});
  final OcTextLayer layer;

  /// how wide the picture is shown (the letters are as big as they will be on it)
  final double width;

  final VoidCallback onDone;

  @override
  State<OcTextEntry> createState() => _OcTextEntryState();
}

class _OcTextEntryState extends State<OcTextEntry> {
  late final _c = TextEditingController(text: widget.layer.text);
  OcTextLayer get l => widget.layer;
  String t(String k) => locator<ConfigService>().t(k);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = math.max(widget.width, 260.0), size = OcEditItem.letters(wide) * l.size, style = OcEditText.style(l, size);
    final keys = MediaQuery.viewInsetsOf(context).bottom, safe = MediaQuery.viewPaddingOf(context).bottom;
    return GestureDetector(
      key: const ValueKey('typing'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDone,   // (beside the words: done, as in WhatsApp)
      child: ColoredBox(
        color: Colors.black.withValues(alpha: .6),
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, 0),
              child: Row(children: [
                OcEditButton(
                  key: const Key('editor-text-font'),
                  label: t('stories.font'),
                  onTap: () => setState(() => l.font = OcType.storyFonts[(OcType.storyFonts.indexOf(l.font) + 1) % OcType.storyFonts.length]),
                  child: Text('Aa', textScaler: TextScaler.noScaling, style: OcType.story(l.font, 18).copyWith(color: Colors.white)),
                ),
                const SizedBox(width: OcSpace.s),
                OcEditButton(
                  key: const Key('editor-text-box'),
                  label: t('stories.highlight'),
                  onTap: () => setState(() => l.boxed = !l.boxed),
                  icon: l.boxed ? Icons.format_color_fill_rounded : Icons.format_color_text_rounded,
                ),
                const Spacer(),
                OcEditDone(key: const Key('editor-text-done'), onTap: widget.onDone),
              ]),
            ),
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 44),   // (beside the size)
                  child: IntrinsicWidth(
                    child: AnimatedContainer(
                      duration: context.motion(OcMotion.swap),
                      constraints: BoxConstraints(minWidth: 40, maxWidth: OcEditItem.line(wide)),   // (its lines break where they will on the picture)
                      padding: OcEditText.padding(size),
                      decoration: OcEditText.box(l, size),
                      child: MediaQuery.withNoTextScaling(
                        child: TextField(
                          key: const Key('editor-layer-text'),
                          controller: _c,
                          autofocus: true,
                          maxLines: null,
                          maxLength: 200,
                          textAlign: TextAlign.center,
                          textCapitalization: TextCapitalization.sentences,
                          cursorColor: style.color,
                          onChanged: (v) => l.text = v,
                          style: style,
                          decoration: const InputDecoration(border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, counterText: '', isCollapsed: true, contentPadding: EdgeInsets.zero),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: Center(child: OcTextSize(value: l.size, onChanged: (v) => setState(() => l.size = v), label: t('app.edit.textSize'))),
                ),
              ]),
            ),
            Padding(
              padding: EdgeInsets.only(top: OcSpace.s, bottom: math.max(keys, safe) + OcSpace.s),
              child: OcColorDots(selected: l.color, onPick: (c) => setState(() => l.color = c), t: t),
            ),
          ]),
        ),
      ),
    );
  }
}

/// How big the words are, at the left of them while they are typed (as in Telegram): up is bigger. Two fingers on the picture
/// do the same later.
class OcTextSize extends StatelessWidget {
  const OcTextSize({super.key, required this.value, required this.onChanged, required this.label});

  /// 1: the ordinary size
  final double value;
  final ValueChanged<double> onChanged;
  final String label;

  static const least = .5, most = 3.0;
  static const _high = 200.0, _knob = 26.0;

  // (each step up is as much bigger as the one before)
  static double _at(double v) => math.log(v / least) / math.log(most / least);

  void _to(double y) => onChanged(least * math.pow(most / least, (1 - (y - _knob / 2) / (_high - _knob)).clamp(0.0, 1.0)));

  @override
  Widget build(BuildContext context) {
    final at = _at(value);
    double next(double by) => least * math.pow(most / least, (at + by).clamp(0.0, 1.0));
    String said(double v) => '${(v * 100).round()}%';
    return Semantics(
      slider: true,
      label: label,
      value: said(value),
      increasedValue: said(next(.1)),
      decreasedValue: said(next(-.1)),
      onIncrease: () => onChanged(next(.1)),
      onDecrease: () => onChanged(next(-.1)),
      child: GestureDetector(
        key: const Key('editor-text-size'),
        behavior: HitTestBehavior.opaque,
        onTap: () {},   // (a tap beside the knob isn't "done")
        onVerticalDragDown: (d) => _to(d.localPosition.dy),
        onVerticalDragUpdate: (d) => _to(d.localPosition.dy),
        child: SizedBox(
          width: 48,
          height: _high,
          child: CustomPaint(painter: _SizePainter(at)),
        ),
      ),
    );
  }
}

/// thin at the bottom, wide at the top, and the knob
class _SizePainter extends CustomPainter {
  const _SizePainter(this.at);
  final double at;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2, k = OcTextSize._knob / 2, top = k, end = size.height - k;
    canvas.drawPath(
      Path()
        ..moveTo(x - 5, top)
        ..arcToPoint(Offset(x + 5, top), radius: const Radius.circular(5))
        ..lineTo(x + 1.2, end)
        ..arcToPoint(Offset(x - 1.2, end), radius: const Radius.circular(1.2))
        ..close(),
      Paint()..color = const Color(0x73FFFFFF),
    );
    final c = Offset(x, end - (end - top) * at);
    canvas
      ..drawCircle(c.translate(0, 1), k, Paint()..color = const Color(0x55000000))
      ..drawCircle(c, k - 1, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_SizePainter old) => old.at != at;
}
