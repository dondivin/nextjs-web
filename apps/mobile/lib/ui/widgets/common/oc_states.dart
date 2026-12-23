import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_button.dart';

/// "Nothing here yet": an icon in a soft circle, a title, a line and maybe one action. With [ghost], the shape of
/// what will come instead of the icon: 3 faded rows like the real ones (a round picture, a name, a line), the
/// last ones fading out.
class OcEmptyState extends StatelessWidget {
  const OcEmptyState({super.key, required this.icon, required this.title, this.text, this.action, this.onAction, this.ghost = false});

  /// faded rows (the shape of the list to come) above the title, in place of the icon
  final bool ghost;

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
          if (ghost) _Ghost(icon: icon) else Container(width: 72, height: 72, decoration: BoxDecoration(color: p.soft, shape: BoxShape.circle), child: Icon(icon, size: 32, color: p.inkSoft)),
          SizedBox(height: ghost ? OcSpace.xxl : OcSpace.l),
          Text(title, textAlign: TextAlign.center, style: OcType.heading.copyWith(color: p.ink)),
          if (text != null) ...[const SizedBox(height: OcSpace.s), Text(text!, textAlign: TextAlign.center, style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.inkSoft))],
          if (action != null) ...[const SizedBox(height: OcSpace.xl), OcButton(label: action!, onTap: onAction, kind: OcButtonKind.soft)],
        ]),
      ),
    );
  }
}

/// The rows to come, faded: a round picture, two lines and the row's own icon at the end, each paler than the last.
class _Ghost extends StatelessWidget {
  const _Ghost({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(h / 2)));
    return ExcludeSemantics(
      child: Column(children: [
        for (final (i, fade) in [1.0, .6, .3].indexed)
          Opacity(
            opacity: fade,
            child: Container(
              margin: EdgeInsets.only(top: i == 0 ? 0 : OcSpace.s),
              padding: const EdgeInsets.all(OcSpace.m),
              decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: p.soft, shape: BoxShape.circle)),
                const SizedBox(width: OcSpace.m),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    bar(i == 1 ? 90 : 120, 10),
                    const SizedBox(height: 8),
                    bar(i == 1 ? 150 : 110, 8),
                  ]),
                ),
                Icon(icon, size: 22, color: i == 0 ? p.action : p.inkSoft.withValues(alpha: .5)),
              ]),
            ),
          ),
      ]),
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
