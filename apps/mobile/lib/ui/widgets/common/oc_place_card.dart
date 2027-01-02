import 'dart:math';

import 'package:flutter/material.dart';

import '../../../models/place.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_bubble_style.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'widgets.dart';

/// A place in a bubble: the map around it with a pin, as wide as a picture, and its name under it (else "Location": the time is never on the map's credit). Where the server has no maps
/// ([source] is null): the pin and the name. A tap opens it.
class OcPlaceCard extends StatelessWidget {
  const OcPlaceCard({super.key, required this.place, required this.source, required this.label, this.mine = false, this.onTap});

  final OcPlace place;
  final ApiConfigMaps? source;

  /// "Location": said of a place without a name
  final String label;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, maps = source, named = place.name.isNotEmpty;
    if (maps == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: _Card(onTap: onTap, leading: Icon(Icons.location_on_outlined, size: 28, color: mine ? p.myText : p.action), title: named ? place.name : label, lines: const [], mine: mine),
      );
    }
    final w = min(MediaQuery.sizeOf(context).width * .66, 280.0);
    final style = OcBubbleStyle(shape: context.ocLook.shape, mine: mine);
    return Semantics(
      button: onTap != null,
      label: named ? '$label, ${place.name}' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: OcQuickTap(
        onTap: onTap,
        child: SizedBox(
          width: w,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // (as wide as the bubble, which a long name above it makes wider; the bubble cuts its upper corners)
            LayoutBuilder(
              builder: (context, c) => ClipRRect(
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(OcBubbleStyle.edge(style.shape))),
                child: OcMap.still(source: maps, label: label, pin: place, size: Size(c.maxWidth, 150)),
              ),
            ),
            Padding(
              // (in line with the words of other messages)
              padding: EdgeInsets.fromLTRB(style.inset - OcBubbleStyle.frame, 8, style.outset - OcBubbleStyle.frame, 0),
              child: Text(named ? place.name : label, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.row.copyWith(color: mine ? p.myText : p.ink)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Someone on TalkBie in a bubble: their picture, name and @username.
class OcContactCard extends StatelessWidget {
  const OcContactCard({super.key, required this.name, this.handle, this.gradient, this.photo, this.mine = false, this.onTap});

  final String name;
  final String? handle, gradient, photo;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Card(
        onTap: onTap,
        leading: OcAvatar(name: name, gradient: gradient, photo: photo, size: 44),
        title: name,
        lines: [?handle],
        mine: mine,
      );
}

/// An invitation to a group or a channel in a bubble: its picture, its name, what it is and how many are in it. Join is under it
/// (OcBubbleAction).
class OcInviteCard extends StatelessWidget {
  const OcInviteCard({super.key, required this.name, required this.lines, this.gradient, this.photo, this.mine = false, this.onTap});

  final String name;
  final List<String> lines;
  final String? gradient, photo;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Card(onTap: onTap, leading: OcAvatar(name: name, gradient: gradient, photo: photo, size: 52), title: name, lines: lines, mine: mine);
}

class _Card extends StatelessWidget {
  const _Card({required this.leading, required this.title, required this.lines, required this.mine, this.onTap});

  final Widget leading;
  final String title;
  final List<String> lines;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, fg = mine ? p.myText : p.ink, soft = mine ? p.myText.withValues(alpha: .75) : p.inkSoft;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(children: [
        leading,
        const SizedBox(width: OcSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: OcType.name.copyWith(color: fg)),
            for (final x in lines) Padding(padding: const EdgeInsets.only(top: 2), child: Text(x, style: OcType.meta.copyWith(color: soft))),
          ]),
        ),
      ]),
    );
  }
}
