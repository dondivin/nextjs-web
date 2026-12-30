import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';

/// Under a group's header while a call is on there: what it is, who is in it, and Join.
class OcLiveCallBar extends StatelessWidget {
  const OcLiveCallBar({super.key, required this.video, required this.title, required this.people, required this.join, required this.onJoin});

  final bool video;
  final String title, people, join;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Container(
      padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.m, OcSpace.s),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
      child: Row(
        children: [
          Icon(video ? Icons.videocam_outlined : Icons.call_outlined, color: p.action, size: 24),
          const SizedBox(width: OcSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink)),
                Text(people, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft)),
              ],
            ),
          ),
          const SizedBox(width: OcSpace.m),
          FilledButton(
            key: const Key('gcall-join'),
            onPressed: onJoin,
            style: FilledButton.styleFrom(backgroundColor: p.action, foregroundColor: p.onAction, minimumSize: const Size(76, 44), shape: const StadiumBorder()),
            child: Text(join),
          ),
        ],
      ),
    );
  }
}
