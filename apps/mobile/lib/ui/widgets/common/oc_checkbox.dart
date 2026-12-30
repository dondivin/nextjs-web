import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';

/// A round tick box with its text (A5 "I'm 18 or older…"). The whole row toggles; [trailing] can hold a link.
class OcCheckbox extends StatelessWidget {
  const OcCheckbox({super.key, required this.value, required this.onChanged, required this.label, this.error, this.trailing});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  /// it must be ticked: red ring and this text under the label
  final String? error;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final d = context.reduceMotion ? Duration.zero : OcMotion.colour;
    return Semantics(
      checked: value,
      label: error == null ? label : '$label. $error',
      enabled: onChanged != null,
      excludeSemantics: true,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: OcShapes.tap),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: AnimatedContainer(
                duration: d,
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? p.action : null,
                  border: value ? null : Border.all(color: error != null ? p.bad : p.inkSoft.withValues(alpha: .6), width: 2),
                ),
                child: OcChange.pop(value: value, child: value ? Icon(Icons.check_rounded, size: 17, color: p.onAction) : const SizedBox.shrink()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: OcType.small.copyWith(height: 1.45, color: p.inkSoft)),
                ?trailing,
                if (error != null)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.error_outline_rounded, size: 16, color: p.bad)),
                        const SizedBox(width: 6),
                        Expanded(child: Text(error!, style: OcType.meta.copyWith(color: p.bad))),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A line of a checklist (A8 "Both match"): a green tick when [ok], else a grey dot.
class OcCheckRow extends StatelessWidget {
  const OcCheckRow({super.key, required this.text, required this.ok});

  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      checked: ok,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(
            width: 16,
            child: OcChange.pop(value: ok, child: ok ? Icon(Icons.check_rounded, size: 16, color: p.ok) : Center(child: Container(width: 6, height: 6, decoration: BoxDecoration(color: p.inkSoft, shape: BoxShape.circle)))),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: OcType.small.copyWith(color: ok ? p.ink : p.inkSoft))),
        ]),
      ),
    );
  }
}
