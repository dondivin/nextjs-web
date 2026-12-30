import 'package:flutter/material.dart';

import '../../common/theme/oc_palette.dart';
import '../../common/theme/oc_style.dart';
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
      builder: (context) => ClipRRect(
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
                  width: 140,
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
                      OcSurface(
                        kind: OcSurfaceKind.theirBubble,
                        radius: 12,
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        child: Text(
                          sample,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OcType.meta.copyWith(color: palette.ink),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OcSurface(
                          kind: OcSurfaceKind.myBubble,
                          radius: 12,
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          child: Text(
                            sampleMine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OcType.meta.copyWith(color: palette.myText),
                          ),
                        ),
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
      ),
    ),
  );
}
