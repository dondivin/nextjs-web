import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';

/// The on / off switch (52 × 32): action colour when on, the "off" token when off.
class OcSwitch extends StatelessWidget {
  const OcSwitch({super.key, required this.value, required this.onChanged, this.label});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    const w = OcShapes.switchWidth, h = OcShapes.switchHeight, knob = h - 6;
    final d = context.reduceMotion ? Duration.zero : OcMotion.colour;
    return Semantics(
      toggled: value,
      label: label,
      enabled: onChanged != null,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: SizedBox(
          height: OcShapes.tap,
          child: Center(
            child: AnimatedContainer(
              duration: d,
              curve: OcMotion.curve,
              width: w,
              height: h,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: value ? p.action : p.off, borderRadius: OcShapes.r(h / 2)),
              child: AnimatedAlign(
                duration: d,
                curve: OcMotion.springy,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: knob,
                  height: knob,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value ? p.onAction : p.card,
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
