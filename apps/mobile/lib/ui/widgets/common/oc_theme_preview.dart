import 'package:flutter/material.dart';

import '../../common/theme/oc_palette.dart';
import '../../common/theme/oc_style.dart';
import '../../common/theme/oc_bubble_style.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

/// One theme in a small card: background, a bubble of each side and the action colour.
class OcThemePreview extends StatelessWidget {
  const OcThemePreview({
    super.key,
    required this.palette,
    required this.style,
    this.width = 160,
    this.height = 132,
    this.sample = 'Goal!',
    this.sampleMine = '2 – 1',
    this.action = 'Join',
  });

  final double width, height;

  /// texts on the preview (translated by the caller)
  final String sample, sampleMine, action;
  final OcPalette palette;
  final OcStyle style;

  @override
  Widget build(BuildContext context) => Theme(
    data: OcTheme.build(palette, style),
    child: Builder(
      builder: (context) {
        // (the bubbles as they come with the app)
        final their = OcBubbleStyle(shape: context.ocLook.shape, mine: false), my = OcBubbleStyle(shape: context.ocLook.shape, mine: true);
        return ClipRRect(
        borderRadius: OcShapes.r(OcShapes.softRadius),
        child: SizedBox(
          width: width,
          height: height,
          child: OcBackground(
            child: Padding(
              padding: const EdgeInsets.all(10),
              // drawn at its natural size, then scaled to fit the card (long names, big text)
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                // (a small picture of the app, not text to read: the phone's text size doesn't change it)
                child: MediaQuery.withNoTextScaling(child: SizedBox(
                  width: (width - 20) * 120 / (height - 20),   // (scaled, it fills the card)
                  height: 120,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        palette.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OcType.label.copyWith(color: palette.ink),
                      ),
                      const Spacer(),
                      Padding(padding: their.room, child: OcSurface(
                        kind: OcSurfaceKind.theirBubble,
                        borderRadius: their.corners,
 shape: their.border(),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(sample, maxLines: 1, style: OcType.meta.copyWith(color: palette.ink))),
                      )),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(padding: my.room, child: OcSurface(
                          kind: OcSurfaceKind.myBubble,
                          borderRadius: my.corners,
 shape: my.border(),
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(sampleMine, maxLines: 1, style: OcType.meta.copyWith(color: palette.myText))),
                        )),
                      ),
                      const SizedBox(height: 6),
                      OcSurface(
                        kind: OcSurfaceKind.action,
                        radius: 12,
                        child: SizedBox(
                          height: 22,
                          child: Center(
                            child: Text(action, style: OcType.label.copyWith(color: palette.onAction)),
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
              ),
            ),
          ),
        ),
      );
      },
    ),
  );
}
