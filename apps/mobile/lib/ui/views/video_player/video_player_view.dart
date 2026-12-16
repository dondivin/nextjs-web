import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../../app/app.locator.dart';
import '../../../services/media_service.dart';
import '../../../services/toast_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../widgets/common/oc_toast.dart';

/// A video, full screen: it plays at once; a tap shows or hides the bar (play / pause, where it is, drag to go
/// elsewhere); ✕ or Back closes. [path] is the file on the phone (it was downloaded and checked first).
class VideoPlayerView extends StatefulWidget {
  const VideoPlayerView({super.key, required this.path, this.title, this.subtitle, this.saveLabel, this.savedLabel, this.saveFailedLabel});

  final String path;
  final String? title, subtitle;

  /// Save to phone: its label (null = no button), and the toasts
  final String? saveLabel, savedLabel, saveFailedLabel;

  @override
  State<VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends State<VideoPlayerView> {
  late final VideoPlayerController _c = VideoPlayerController.file(File(widget.path));
  bool _ready = false, _failed = false, _bar = true, _saving = false;

  /// put it in the phone's gallery (it asks for its own permission the first time)
  Future<void> _save() async {
    setState(() => _saving = true);
    final toast = locator<ToastService>();
    try {
      await locator<MediaService>().saveVideo(widget.path);
      if (widget.savedLabel != null) toast.show(widget.savedLabel!, kind: OcToastKind.ok);
    } catch (_) {
      if (widget.saveFailedLabel != null) toast.show(widget.saveFailedLabel!, kind: OcToastKind.bad);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _c.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      unawaited(_c.play());
    }).catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _toggle() async {
    if (_c.value.isPlaying) {
      await _c.pause();
    } else {
      // (at the end: from the start again)
      if (_c.value.position >= _c.value.duration) await _c.seekTo(Duration.zero);
      await _c.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: const Key('video-surface'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _bar = !_bar),
                child: Center(
                  child: _failed
                      ? const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)
                      : !_ready
                          ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                          : AspectRatio(aspectRatio: _c.value.aspectRatio, child: VideoPlayer(_c)),
                ),
              ),
            ),
            SafeArea(
              child: AnimatedOpacity(
                opacity: _bar ? 1 : 0,
                duration: context.reduceMotion ? Duration.zero : OcMotion.press,
                child: IgnorePointer(
                  ignoring: !_bar,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.l, 0),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.close_rounded, color: Colors.white),
                            ),
                            const SizedBox(width: OcSpace.s),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (widget.title != null) Text(widget.title!, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: Colors.white)),
                                  if (widget.subtitle != null) Text(widget.subtitle!, style: OcType.meta.copyWith(color: Colors.white70)),
                                ],
                              ),
                            ),
                            if (widget.saveLabel != null)
                              IconButton(
                                key: const Key('video-save'),
                                tooltip: widget.saveLabel,
                                onPressed: _saving ? null : _save,
                                icon: _saving ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.download_rounded, color: Colors.white),
                              ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (_ready)
                        ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: _c,
                          builder: (context, v, _) => Padding(
                            padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.l),
                            child: Row(
                              children: [
                                IconButton(
                                  key: const Key('video-toggle'),
                                  onPressed: _toggle,
                                  icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 30),
                                ),
                                Text(_clock(v.position), style: OcType.meta.copyWith(color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()])),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: VideoProgressIndicator(
                                    _c,
                                    allowScrubbing: true,
                                    colors: const VideoProgressColors(playedColor: Colors.white, bufferedColor: Colors.white30, backgroundColor: Colors.white12),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(_clock(v.duration), style: OcType.meta.copyWith(color: Colors.white70, fontFeatures: const [FontFeature.tabularFigures()])),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
