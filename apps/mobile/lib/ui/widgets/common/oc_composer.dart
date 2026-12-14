import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_button.dart';
import 'oc_pressable.dart';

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
  });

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
              if (recording != null)
                recording!
              else
                ListenableBuilder(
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
                          child: Container(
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
                        if (onMic != null && text.isEmpty && slowLeft == 0)
                          OcPressable(
                            key: const Key('composer-mic'),
                            onTap: onMic,
                            label: micLabel,
                            child: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
                              child: Icon(Icons.mic_none_rounded, color: p.onAction),
                            ),
                          )
                        else
                          OcPressable(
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
                      ],
                    );
                  },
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
    this.cancelLabel = 'Delete',
    this.sendLabel = 'Send',
  });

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
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: p.bad, shape: BoxShape.circle),
                ),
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
