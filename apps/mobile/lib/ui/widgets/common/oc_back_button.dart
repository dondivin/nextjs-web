import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import 'oc_pressable.dart';

/// The back chevron of every header (44 × 44, no background; design A4 "Back").
class OcBackButton extends StatelessWidget {
  const OcBackButton({super.key, required this.label, this.onTap});

  /// what a screen reader says ("Back")
  final String label;

  /// default: close this screen
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OcPressable(
        label: label,
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        child: SizedBox.square(dimension: OcShapes.tap, child: Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: context.oc.ink)),
      );
}
