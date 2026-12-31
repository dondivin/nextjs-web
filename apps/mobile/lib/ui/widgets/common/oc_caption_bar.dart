import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_edit_motion.dart';
import 'oc_moving.dart';
import 'oc_pressable.dart';

/// Under what is about to be sent (a photo, a video, a document), on black: its caption and Send.
class OcCaptionBar extends StatelessWidget {
  const OcCaptionBar({super.key, required this.controller, required this.hint, required this.sendLabel, required this.onSend, this.busy = false, this.end});

  final TextEditingController controller;
  final String hint, sendLabel;
  final VoidCallback onSend;
  final bool busy;

  /// a button at the end of the caption ("view once")
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: EdgeInsets.only(left: 18, right: end != null ? 4 : 18),
          decoration: BoxDecoration(color: const Color(0xE6262626), borderRadius: OcShapes.r(26)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: TextField(
                key: const Key('editor-caption'),
                controller: controller,
                readOnly: busy,
                style: OcType.message.copyWith(color: Colors.white),
                cursorColor: Colors.white,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 4,
                minLines: 1,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  hintText: hint,
                  hintStyle: OcType.message.copyWith(color: Colors.white60),
                ),
              ),
            ),
            ?end,
          ]),
        ),
      ),
      const SizedBox(width: OcSpace.s),
      OcPressable(
        key: const Key('editor-send'),
        onTap: onSend,
        label: sendLabel,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
          child: Center(
            child: OcSwap.grow(
              resize: false,
              child: busy
                  ? OcRing(key: const ValueKey('busy'), part: null, size: 40, color: p.onAction, back: Colors.transparent)
                  : Icon(Icons.arrow_upward_rounded, key: const ValueKey('send'), color: p.onAction),
            ),
          ),
        ),
      ),
    ]);
  }
}
