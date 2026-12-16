import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_button.dart';
import 'oc_message_parts.dart';
import 'oc_pressable.dart';

/// How a press on the microphone ended: let go (send), slid left (throw away), slid up (keep recording, hands free).
enum OcMicRelease { send, cancel, lock }

/// The message bar (C4): + (attach, when pictures are allowed here), the text box (grows to 5 lines; a counter near
/// the limit), Send. During slow mode Send shows the seconds left. Sits on the dock surface.
class OcComposer extends StatelessWidget {
  const OcComposer({
    super.key,
    required this.controller,
    required this.hint,
    required this.onSend,
    required this.sendLabel,
    this.onAttach,
    this.attachLabel = 'Attach',
    this.maxLength = 400,
    this.slowLeft = 0,
    this.focusNode,
    this.top,
    this.onMic,
    this.micLabel = 'Record a voice message',
    this.recording,
    this.onStickers,
    this.stickersLabel = 'Stickers',
    this.stickersOpen = false,
    this.onMicHoldStart,
    this.onMicHoldMove,
    this.onMicRelease,
    this.holdBar,
  });

  /// C5: hold the microphone to record, slide left to throw it away, up to lock, let go to send (null = tap only)
  final VoidCallback? onMicHoldStart;
  final ValueChanged<Offset>? onMicHoldMove;
  final ValueChanged<OcMicRelease>? onMicRelease;

  /// while the microphone is held: this takes the text box's place (the microphone itself stays where it is, so the
  /// press goes on)
  final Widget? holdBar;

  /// C5: the microphone (in place of Send while the box is empty); null = no voice messages here
  final VoidCallback? onMic;
  final String micLabel;

  /// C5: while recording, this bar takes the box's place (OcRecordingBar)
  final Widget? recording;

  /// C8: the smiley in the box opens the sticker tray (null = no stickers here)
  final VoidCallback? onStickers;
  final String stickersLabel;

  /// the tray is open: the button shows the keyboard instead
  final bool stickersOpen;

  final TextEditingController controller;
  final String hint;
  final VoidCallback onSend;
  final String sendLabel;

  /// null: no attach button (pictures not allowed here)
  final VoidCallback? onAttach;
  final String attachLabel;
  final int maxLength;

  /// slow mode: seconds before the next message
  final int slowLeft;
  final FocusNode? focusNode;

  /// above the bar: the reply bar (C3)
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.dock,
      radius: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: OcSpace.s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (top != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: top!),
              AnimatedSwitcher(
                duration: context.reduceMotion ? Duration.zero : OcMotion.swap,
                switchInCurve: OcMotion.curve,
                switchOutCurve: OcMotion.curve,
                // (the recording bar slides up into the bar's place, the bar fades away)
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                layoutBuilder: (current, previous) => Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
                child: recording != null
                    ? KeyedSubtree(key: const ValueKey('recording'), child: recording!)
                    : ListenableBuilder(
                        key: const ValueKey('bar'),
                        listenable: controller,
                        builder: (context, _) {
                          final text = controller.text.trim();
                          final left = maxLength - controller.text.runes.length;
                          final canSend = text.isNotEmpty && slowLeft == 0 && left >= 0;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (onAttach != null)
                                OcPressable(
                                  onTap: onAttach,
                                  label: attachLabel,
                                  child: SizedBox.square(dimension: 46, child: Icon(Icons.add_rounded, color: p.ink, size: 24)),
                                )
                              else
                                const SizedBox(width: 4),
                              const SizedBox(width: 4),
                              Expanded(
                                child: holdBar ?? Container(
                                  constraints: const BoxConstraints(minHeight: 46),
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(23)),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: controller,
                                          focusNode: focusNode,
                                          minLines: 1,
                                          maxLines: 5,
                                          textCapitalization: TextCapitalization.sentences,
                                          keyboardType: TextInputType.multiline,
                                          style: OcType.message.copyWith(fontSize: 16, color: p.ink),
                                          decoration: InputDecoration(
                                            isDense: true,
                                            border: InputBorder.none,
                                            hintText: hint,
                                            hintStyle: OcType.message.copyWith(fontSize: 16, color: p.inkSoft),
                                            contentPadding: const EdgeInsets.symmetric(vertical: 13),
                                          ),
                                        ),
                                      ),
                                      if (onStickers != null)
                                        OcPressable(
                                          key: const Key('composer-stickers'),
                                          onTap: onStickers,
                                          label: stickersLabel,
                                          selected: stickersOpen,
                                          child: Padding(
                                            padding: const EdgeInsets.only(left: 6, bottom: 11),
                                            child: Icon(stickersOpen ? Icons.keyboard_outlined : Icons.emoji_emotions_outlined, color: p.inkSoft, size: 24),
                                          ),
                                        ),
                                      if (left < 40)
                                        Padding(
                                          padding: const EdgeInsets.only(left: 6, bottom: 14),
                                          child: Text('$left', style: OcType.label.copyWith(color: left < 0 ? p.bad : p.inkSoft)),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              AnimatedSwitcher(
                                duration: context.reduceMotion ? Duration.zero : OcMotion.swap,
                                switchInCurve: OcMotion.curve,
                                switchOutCurve: OcMotion.curve,
                                // (one turns into the other: the old one shrinks away while the new one grows in)
                                transitionBuilder: (child, a) => ScaleTransition(
                                  scale: Tween(begin: .6, end: 1.0).animate(a),
                                  child: FadeTransition(opacity: a, child: child),
                                ),
                                child: onMic != null && text.isEmpty && slowLeft == 0
                                    ? _HoldMic(
                                        key: const Key('composer-mic'),
                                        label: micLabel,
                                        onTap: onMic!,
                                        onStart: onMicHoldStart,
                                        onMove: onMicHoldMove,
                                        onRelease: onMicRelease,
                                      )
                                    : OcPressable(
                                        key: const Key('composer-send'),
                                        onTap: canSend ? onSend : null,
                                        label: sendLabel,
                                        child: AnimatedContainer(
                                          duration: OcMotion.colour,
                                          width: 46,
                                          height: 46,
                                          decoration: BoxDecoration(color: canSend || slowLeft > 0 ? p.action : p.soft, shape: BoxShape.circle),
                                          child: Center(
                                            child: slowLeft > 0
                                                ? Text('$slowLeft', style: OcType.score(20).copyWith(color: p.onAction))
                                                : Icon(Icons.arrow_upward_rounded, color: canSend ? p.onAction : p.inkSoft),
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// C5 Recording a voice message: delete, the red dot and the time, the live waveform, Send.
class OcRecordingBar extends StatelessWidget {
  const OcRecordingBar({
    super.key,
    required this.time,
    required this.levels,
    required this.onCancel,
    required this.onSend,
    this.onReview,
    this.reviewLabel = 'Listen before sending',
    this.cancelLabel = 'Delete',
    this.sendLabel = 'Send',
  });

  /// stop here and listen before sending (null = no such button)
  final VoidCallback? onReview;
  final String reviewLabel;

  /// "0:07"
  final String time;

  /// the last levels, 0–1
  final List<double> levels;
  final VoidCallback onCancel, onSend;
  final String cancelLabel, sendLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Row(
      children: [
        OcPressable(
          key: const Key('recording-cancel'),
          onTap: onCancel,
          label: cancelLabel,
          child: SizedBox.square(dimension: 46, child: Icon(Icons.delete_outline_rounded, color: p.bad)),
        ),
        Expanded(
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(23)),
            child: Row(
              children: [
                const _RecDot(),
                const SizedBox(width: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    time,
                    style: OcType.meta.copyWith(fontWeight: FontWeight.w600, color: p.ink, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ExcludeSemantics(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        for (final l in levels)
                          Container(
                            width: 3,
                            height: 4 + 22 * l,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(color: p.action, borderRadius: OcShapes.r(2)),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (onReview != null)
          OcPressable(
            key: const Key('recording-review'),
            onTap: onReview,
            label: reviewLabel,
            child: SizedBox.square(dimension: 46, child: Icon(Icons.pause_circle_outline_rounded, color: p.action, size: 28)),
          ),
        const SizedBox(width: 6),
        OcPressable(
          key: const Key('recording-send'),
          onTap: onSend,
          label: sendLabel,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
            child: Icon(Icons.arrow_upward_rounded, color: p.onAction),
          ),
        ),
      ],
    );
  }
}

/// "Replying to Kofi" with the quoted line and ✕ (C3).
class OcReplyBar extends StatelessWidget {
  const OcReplyBar({super.key, required this.title, required this.text, required this.onCancel, this.cancelLabel = 'Cancel', this.icon});

  /// default: the reply arrow (editing: a pencil)
  final IconData? icon;
  final String title;
  final String text;
  final VoidCallback onCancel;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: OcShapes.r(16),
        border: Border(left: BorderSide(color: p.action, width: 3)),
      ),
      child: Row(
        children: [
          Icon(icon ?? Icons.reply_rounded, size: 18, color: p.action),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OcType.meta.copyWith(fontWeight: FontWeight.w600, color: p.action),
                ),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400, color: p.inkSoft),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: cancelLabel,
            onPressed: onCancel,
            icon: Icon(Icons.close_rounded, color: p.inkSoft, size: 20),
          ),
        ],
      ),
    );
  }
}

/// What shows instead of the message bar when you can't write here (C13): an icon, the reason, maybe buttons.
class OcGateCard extends StatelessWidget {
  const OcGateCard({super.key, required this.icon, required this.text, this.action, this.onAction, this.second, this.onSecond, this.busy = false});

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final String? second;
  final VoidCallback? onSecond;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.dock,
      radius: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: OcSpace.s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.l, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 20, color: p.inkSoft),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        text,
                        style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400, height: 1.4, color: p.inkSoft),
                      ),
                    ),
                  ],
                ),
              ),
              if (action != null) ...[const SizedBox(height: OcSpace.m), OcButton(label: action!, onTap: onAction, busy: busy, expand: true)],
              if (second != null) OcButton(label: second!, kind: OcButtonKind.plain, onTap: busy ? null : onSecond, expand: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// The red dot of the recording bar: it breathes (faint, full, faint…) while recording; still when the phone asks to
/// reduce motion.
class _RecDot extends StatefulWidget {
  const _RecDot();

  @override
  State<_RecDot> createState() => _RecDotState();
}

class _RecDotState extends State<_RecDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!context.reduceMotion) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: .35, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: context.oc.bad, shape: BoxShape.circle),
    ),
  );
}

/// The microphone: a tap starts a recording with the bar (hands free); holding it records while it is held: let go
/// to send, slide left to throw it away, slide up to lock. A quick press and a hold are told apart after [_holdAfter].
class _HoldMic extends StatefulWidget {
  const _HoldMic({super.key, required this.label, required this.onTap, this.onStart, this.onMove, this.onRelease});

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onStart;
  final ValueChanged<Offset>? onMove;
  final ValueChanged<OcMicRelease>? onRelease;

  static const _holdAfter = Duration(milliseconds: 220);

  /// how far to slide
  static const cancelDx = -90.0, lockDy = -80.0;

  @override
  State<_HoldMic> createState() => _HoldMicState();
}

class _HoldMicState extends State<_HoldMic> {
  bool _down = false, _held = false;
  Offset _origin = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final holds = widget.onStart != null && widget.onRelease != null;
    return Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            TapGestureRecognizer.new,
            (r) {
              r.onTapDown = (_) {
                setState(() => _down = true);
              };
              r.onTapCancel = () {
                setState(() => _down = false);
              };
              r.onTap = () {
                setState(() => _down = false);
                widget.onTap();
              };
            },
          ),
          if (holds)
            LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: _HoldMic._holdAfter),
              (r) {
                r.onLongPressStart = (d) {
                  _origin = d.globalPosition;
                  setState(() => _held = true);
                  widget.onStart!();
                };
                r.onLongPressMoveUpdate = (d) {
                  widget.onMove?.call(d.globalPosition - _origin);
                };
                r.onLongPressEnd = (d) {
                  final o = d.globalPosition - _origin;
                  setState(() {
                    _held = false;
                    _down = false;
                  });
                  widget.onRelease!(o.dx < _HoldMic.cancelDx ? OcMicRelease.cancel : o.dy < _HoldMic.lockDy ? OcMicRelease.lock : OcMicRelease.send);
                };
                r.onLongPressCancel = () {
                  setState(() {
                    _held = false;
                    _down = false;
                  });
                };
              },
            ),
        },
        child: AnimatedScale(
          scale: _held ? 1.3 : _down ? OcMotion.pressScale : 1,
          duration: context.reduceMotion ? Duration.zero : OcMotion.press,
          curve: OcMotion.curve,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
            child: Icon(Icons.mic_none_rounded, color: p.onAction),
          ),
        ),
      ),
    );
  }
}

/// What takes the text box's place while the microphone is held: the red dot, the time, and "‹ Slide to cancel", which
/// fades as the finger goes left; a lock shows as it goes up. [offset] is where the finger is from where it began.
class OcHoldBar extends StatelessWidget {
  const OcHoldBar({super.key, required this.time, required this.offset, required this.cancelText, required this.lockText});

  final String time, cancelText, lockText;
  final ValueListenable<Offset> offset;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Container(
      key: const Key('hold-bar'),
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(23)),
      child: Row(
        children: [
          const _RecDot(),
          const SizedBox(width: 8),
          Text(time, style: OcType.meta.copyWith(fontWeight: FontWeight.w600, color: p.ink, fontFeatures: const [FontFeature.tabularFigures()])),
          Expanded(
            child: ValueListenableBuilder<Offset>(
              valueListenable: offset,
              builder: (context, o, _) {
                final cancel = o.dx < _HoldMic.cancelDx, lock = o.dy < _HoldMic.lockDy && !cancel;
                final fade = (1 + o.dx / 160).clamp(.25, 1.0);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (lock) ...[Icon(Icons.lock_outline_rounded, size: 18, color: p.action), const SizedBox(width: 6), Text(lockText, style: OcType.meta.copyWith(color: p.action, fontWeight: FontWeight.w600))]
                    else
                      Opacity(
                        opacity: cancel ? 1 : fade,
                        child: Transform.translate(
                          offset: Offset(o.dx.clamp(-120.0, 0.0) * .3, 0),
                          child: Text('‹ $cancelText', style: OcType.meta.copyWith(color: cancel ? p.bad : p.inkSoft, fontWeight: cancel ? FontWeight.w600 : FontWeight.w400)),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A recording kept to listen to before it is sent: delete, play / pause with the waveform going along, Send.
class OcDraftBar extends StatelessWidget {
  const OcDraftBar({
    super.key,
    required this.peaks,
    required this.length,
    required this.seconds,
    required this.playing,
    required this.position,
    required this.onPlay,
    required this.onSeek,
    required this.onDelete,
    required this.onSend,
    this.deleteLabel = 'Delete',
    this.sendLabel = 'Send',
  });

  final List<int> peaks;
  final String length;
  final double seconds;
  final bool playing;
  final Stream<Duration>? position;
  final VoidCallback onPlay, onDelete, onSend;
  final ValueChanged<double> onSeek;
  final String deleteLabel, sendLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Row(
      children: [
        OcPressable(
          key: const Key('draft-delete'),
          onTap: onDelete,
          label: deleteLabel,
          child: SizedBox.square(dimension: 46, child: Icon(Icons.delete_outline_rounded, color: p.bad)),
        ),
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(23)),
            child: OcVoiceView(peaks: peaks, length: length, seconds: seconds, playing: playing, position: position, onPlay: onPlay, onSeek: onSeek, width: double.infinity),
          ),
        ),
        const SizedBox(width: 6),
        OcPressable(
          key: const Key('draft-send'),
          onTap: onSend,
          label: sendLabel,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
            child: Icon(Icons.arrow_upward_rounded, color: p.onAction),
          ),
        ),
      ],
    );
  }
}
