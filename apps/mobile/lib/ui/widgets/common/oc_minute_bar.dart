import 'package:flutter/material.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../../utils/format.dart';
import 'oc_back_button.dart';

/// J13 Travel through the match: "Reading from 58'" with a way back to Live, over a slider from kick-off to now with
/// a dot at each goal. Replaces the room's header while reading back.
class OcMinuteBar extends StatelessWidget {
  const OcMinuteBar({
    super.key,
    required this.minute,
    required this.max,
    required this.goals,
    required this.onChanged,
    required this.onLive,
    required this.title,
    required this.liveLabel,
    required this.backLabel,
  });

  final int minute, max;

  /// minutes with a goal (a dot on the track)
  final List<int> goals;
  final ValueChanged<int> onChanged;
  final VoidCallback onLive;
  final String title, liveLabel, backLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final top = max < 1 ? 1 : max;
    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(OcSpace.xs, OcSpace.xs, OcSpace.m, OcSpace.s),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          OcBackButton(label: backLabel, onTap: onLive),
          Expanded(child: Semantics(header: true, liveRegion: true, child: Text(title, textAlign: TextAlign.center, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.ink)))),
          TextButton(key: const Key('travel-live'), onPressed: onLive, child: Text(liveLabel, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.action))),
        ]),
        LayoutBuilder(builder: (context, box) {
          const pad = 24.0;   // (the slider's own side padding)
          final width = box.maxWidth - 2 * pad;
          return SizedBox(
            height: 40,
            child: Stack(alignment: Alignment.center, children: [
              for (final g in goals.where((g) => g >= 0 && g <= top))
                Positioned(
                  left: pad + width * g / top - 4,
                  child: ExcludeSemantics(child: Container(width: 8, height: 8, decoration: BoxDecoration(color: p.ink, shape: BoxShape.circle, border: Border.all(color: p.card, width: 1.5)))),
                ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: p.action,
                  inactiveTrackColor: p.soft,
                  thumbColor: p.action,
                  overlayColor: p.action.withValues(alpha: .12),
                  trackHeight: 4,
                ),
                child: Slider(
                  key: const Key('travel-slider'),
                  value: minute.clamp(0, top).toDouble(),
                  max: top.toDouble(),
                  divisions: top,
                  label: OcFormat.minute(minute),
                  semanticFormatterCallback: (v) => OcFormat.minute(v.round()),
                  onChanged: (v) => onChanged(v.round()),
                ),
              ),
            ]),
          );
        }),
      ]),
    );
  }
}
