import 'package:flutter/widgets.dart';

import '../../common/theme/oc_tokens.dart';

/// Side margins of the screen around [child] (fields, cards, notices).
class OcInset extends StatelessWidget {
  const OcInset(this.child, {super.key, this.margin = OcSpace.screen});

  final Widget child;
  final double margin;

  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.symmetric(horizontal: margin), child: child);
}
