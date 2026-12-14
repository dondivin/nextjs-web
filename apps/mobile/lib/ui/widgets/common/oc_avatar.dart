import 'package:flutter/material.dart';

import '../../../utils/format.dart';
import '../../../utils/gradient.dart';
import '../../common/theme/oc_theme.dart';

/// A person's or room's picture: the photo, else the initials on their colour (a `linear-gradient(…)` from the API).
/// [online] adds the green dot; [story] draws the ring (action colour when unseen, a line when seen).
class OcAvatar extends StatelessWidget {
  const OcAvatar({super.key, required this.name, this.photo, this.gradient, this.size = 52, this.online = false, this.story});

  final String name;

  /// a full image URL (use ApiService.fileUrl for the API's relative ones)
  final String? photo;
  final String? gradient;
  final double size;
  final bool online;

  /// null: no story; true: unseen; false: seen
  final bool? story;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final g = OcGradient.parse(gradient);
    Widget face = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: g == null ? p.action : null, gradient: g),
      child: Text(
        OcFormat.initials(name),
        style: TextStyle(color: g == null ? p.onAction : Colors.white, fontSize: size * .33, fontWeight: FontWeight.w600, height: 1),
      ),
    );
    if (photo != null) {
      face = ClipOval(
        child: Image.network(photo!, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => face, gaplessPlayback: true),
      );
    }
    if (story != null) {
      final ring = size * .055;
      face = Container(
        padding: EdgeInsets.all(ring),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: story! ? p.action : p.line, width: ring)),
        child: face,
      );
    }
    final total = size + (story != null ? size * .22 : 0);
    return Semantics(
      label: name,
      image: true,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: total,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          face,
          if (online)
            Positioned(
              right: total * .02,
              bottom: total * .02,
              child: Container(
                width: size * .27,
                height: size * .27,
                decoration: BoxDecoration(shape: BoxShape.circle, color: p.ok, border: Border.all(color: p.ground, width: size * .05)),
              ),
            ),
        ]),
      ),
    );
  }
}
