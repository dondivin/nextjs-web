import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../common/theme/oc_type.dart';
import 'oc_change.dart';

/// Play or pause, where the video is, and its length; a drag on the line goes elsewhere.
class OcVideoBar extends StatelessWidget {
  const OcVideoBar(this.c, {super.key, this.playLabel, this.pauseLabel});

  /// the button, for a screen reader
  final String? playLabel, pauseLabel;
  final VideoPlayerController c;

  static String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _toggle() async {
    if (c.value.isPlaying) return c.pause();
    // (at the end: from the start again)
    if (c.value.position >= c.value.duration) await c.seekTo(Duration.zero);
    await c.play();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: c,
        builder: (context, v, _) {
          final style = OcType.meta.copyWith(color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()]);
          return Row(children: [
            IconButton(key: const Key('video-toggle'), tooltip: v.isPlaying ? pauseLabel : playLabel, onPressed: _toggle, icon: OcChange.pop(value: v.isPlaying, child: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 30))),
            Text(_clock(v.position), style: style),
            const SizedBox(width: 10),
            Expanded(
              child: VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 14), colors: const VideoProgressColors(playedColor: Colors.white, bufferedColor: Colors.white30, backgroundColor: Colors.white12)),
            ),
            const SizedBox(width: 10),
            Text(_clock(v.duration), style: style.copyWith(color: Colors.white70)),
          ]);
        },
      );
}
