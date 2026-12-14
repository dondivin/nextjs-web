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
  });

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
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (top != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: top!),
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final text = controller.text.trim();
                final left = maxLength - controller.text.runes.length;
                final canSend = text.isNotEmpty && slowLeft == 0 && left >= 0;
                return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (onAttach != null)
                    OcPressable(onTap: onAttach, label: attachLabel, child: SizedBox.square(dimension: 46, child: Icon(Icons.add_rounded, color: p.ink, size: 24)))
                  else
                    const SizedBox(width: 4),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(23)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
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
                        if (left < 40)
                          Padding(
                            padding: const EdgeInsets.only(left: 6, bottom: 14),
                            child: Text('$left', style: OcType.label.copyWith(color: left < 0 ? p.bad : p.inkSoft)),
                          ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 6),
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
                ]);
              },
            ),
          ]),
        ),
      ),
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
      decoration: BoxDecoration(color: p.soft, borderRadius: OcShapes.r(16), border: Border(left: BorderSide(color: p.action, width: 3))),
      child: Row(children: [
        Icon(icon ?? Icons.reply_rounded, size: 18, color: p.action),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w600, color: p.action)),
            Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400, color: p.inkSoft)),
          ]),
        ),
        IconButton(tooltip: cancelLabel, onPressed: onCancel, icon: Icon(Icons.close_rounded, color: p.inkSoft, size: 20)),
      ]),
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
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              liveRegion: true,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 20, color: p.inkSoft),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: OcType.body.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400, height: 1.4, color: p.inkSoft))),
              ]),
            ),
            if (action != null) ...[const SizedBox(height: OcSpace.m), OcButton(label: action!, onTap: onAction, busy: busy, expand: true)],
            if (second != null) OcButton(label: second!, kind: OcButtonKind.plain, onTap: busy ? null : onSecond, expand: true),
          ]),
        ),
      ),
    );
  }
}
