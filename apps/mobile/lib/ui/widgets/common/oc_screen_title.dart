import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

/// The big title of a form screen and its intro (28 / 600 and 15.5; A4 "Welcome back.").
class OcScreenTitle extends StatelessWidget {
  const OcScreenTitle({super.key, required this.title, this.intro, this.center = false});

  final String title;
  final String? intro;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final align = center ? TextAlign.center : TextAlign.start;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
      child: Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(title, textAlign: align, style: OcType.title.copyWith(fontSize: center ? 22 : 28, height: 1.12, letterSpacing: center ? -.2 : -.56, color: p.ink))),
        if (intro != null && intro!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(intro!, textAlign: align, style: OcType.message.copyWith(fontSize: 15.5, height: 1.45, color: p.inkSoft)),
        ],
      ]),
    );
  }
}
