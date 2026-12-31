import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_type.dart';

/// Something to know, or what went wrong ([bad]): plain small words under the thing they are about, as WhatsApp and Telegram write
/// them. Never a box, a coloured edge or an icon (owner, 2026-12-31). Read out at once by screen readers.
class OcNotice extends StatelessWidget {
  const OcNotice(this.text, {super.key, this.bad = false});

  final String text;
  final bool bad;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        container: true,
        child: SizedBox(width: double.infinity, child: Text(text, style: OcType.meta.copyWith(height: 1.4, color: bad ? context.oc.bad : context.oc.inkSoft))),
      );
}
