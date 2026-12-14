import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_button.dart';

/// "Nothing here yet": an icon in a soft circle, a title, a line and maybe one action.
class OcEmptyState extends StatelessWidget {
  const OcEmptyState({super.key, required this.icon, required this.title, this.text, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String? text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(OcSpace.xxxl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 72, height: 72, decoration: BoxDecoration(color: p.soft, shape: BoxShape.circle), child: Icon(icon, size: 32, color: p.inkSoft)),
          const SizedBox(height: OcSpace.l),
          Text(title, textAlign: TextAlign.center, style: OcType.heading.copyWith(color: p.ink)),
          if (text != null) ...[const SizedBox(height: OcSpace.s), Text(text!, textAlign: TextAlign.center, style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.inkSoft))],
          if (action != null) ...[const SizedBox(height: OcSpace.xl), OcButton(label: action!, onTap: onAction, kind: OcButtonKind.soft)],
        ]),
      ),
    );
  }
}

/// Something failed: the message and a "Try again" button. Pass the OcError's message.
class OcErrorState extends StatelessWidget {
  const OcErrorState({super.key, required this.message, required this.retryLabel, this.onRetry, this.offline = false});

  final String message;
  final String retryLabel;
  final VoidCallback? onRetry;
  final bool offline;

  @override
  Widget build(BuildContext context) => OcEmptyState(
        icon: offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
        title: message,
        action: onRetry == null ? null : retryLabel,
        onAction: onRetry,
      );
}
