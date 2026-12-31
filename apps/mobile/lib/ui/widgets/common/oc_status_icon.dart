import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';

/// The big icon of a state screen (clock, no network, envelope): bare, in the action colour, never on or in a circle.
class OcStatusIcon extends StatelessWidget {
  const OcStatusIcon({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: Icon(icon, size: 56, color: context.oc.action));
}
