import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../models/gif.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_change.dart';
import 'oc_message_parts.dart' show OcPhotoView;
import 'oc_moving.dart';
import 'oc_pressable.dart';
import 'oc_quick_tap.dart';
import 'oc_skeleton.dart';

/// An animated picture that can stand still: it plays while [playing], else it stays on the frame it is at (the first
/// one, when it never played).
class _Moving extends StatefulWidget {
  const _Moving({super.key, required this.url, required this.playing, required this.failed});

  /// its file here (`file:`), or its web address (only while picking one)
  final String url;
  final bool playing;

  /// shown when it can't be loaded
  final Widget failed;

  @override
  State<_Moving> createState() => _MovingState();
}

class _MovingState extends State<_Moving> {
  /// (a stopped picture isn't loaded at all: it stops once its first frame is there)
  bool _here = false;

  @override
  Widget build(BuildContext context) => TickerMode(
        enabled: widget.playing || !_here,
        child: Image(
          image: widget.url.startsWith('file:') ? FileImage(File.fromUri(Uri.parse(widget.url))) as ImageProvider : NetworkImage(widget.url),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          frameBuilder: (context, child, frame, sync) {
            if (frame != null && !_here) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _here = true);
              });
            }
            return AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: context.motion(OcMotion.fade), child: child);
          },
          errorBuilder: (_, _, _) => widget.failed,
        ),
      );
}

/// A GIF in a bubble. It plays by itself, and a tap opens it like a photo ([onTap]); when the phone asks for less motion it stands
/// still here (it plays once opened). It is shown from its file on this phone ([at]; null: not here). [load] given: a tap downloads it.
class OcGifView extends StatefulWidget {
  const OcGifView({super.key, required this.gif, required this.at, required this.label, this.onTap, this.openLabel = '', this.load, this.loadLabel = '', this.moving});

  final OcGif gif;
  final String? at;

  /// its file is on its way
  final OcMoving? moving;

  /// "GIF"; [openLabel]: what a tap does, for screen readers
  final String label, openLabel;

  /// null: no taps here (the picture in the message's menu)
  final VoidCallback? onTap;
  final VoidCallback? load;
  final String loadLabel;

  @override
  State<OcGifView> createState() => _OcGifViewState();
}

class _OcGifViewState extends State<OcGifView> {
  int _try = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, gif = widget.gif, at = widget.at, waits = at == null && widget.load != null, plays = !context.reduceMotion;
    final w = min(MediaQuery.sizeOf(context).width * .62, 280.0), h = (w / gif.ratio).clamp(110.0, 340.0);
    final tap = widget.onTap == null ? null : waits ? widget.load : widget.onTap;
    Widget pill(IconData icon, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: Colors.black54, borderRadius: OcShapes.r(18)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 20, color: Colors.white),
            const SizedBox(width: 6),
            Text(text, style: OcType.label.copyWith(color: Colors.white)),
          ]),
        );
    return Semantics(
      image: true,
      button: tap != null,
      label: [widget.label, if (gif.title.isNotEmpty) gif.title].join(', '),
      hint: tap == null ? null : waits ? widget.loadLabel : widget.openLabel,
      excludeSemantics: true,
      onTap: tap,
      child: OcQuickTap(
        onTap: tap,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(fit: StackFit.expand, children: [
            if (waits) ColoredBox(color: p.soft) else ...[
              OcSkeleton(child: OcSkeletonBox(height: h, radius: 0)),
              if (at != null) _Moving(
                key: ValueKey(_try),
                url: at,
                playing: plays,
                failed: OcQuickTap(
                  key: const Key('gif-again'),
                  onTap: tap == null ? null : () => setState(() => _try++),
                  child: ColoredBox(color: p.soft, child: Center(child: Icon(Icons.refresh_rounded, size: 30, color: p.inkSoft))),
                ),
              ),
            ],
            Center(
              child: OcMovingMark(
                moving: widget.moving,
                idle: IgnorePointer(
                  child: OcChange.pop(
                    value: (waits, plays),
                    child: waits ? pill(Icons.download_rounded, widget.label) : plays || at == null ? const SizedBox.shrink() : pill(Icons.play_arrow_rounded, widget.label),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// GIFs to pick, in the order they came: each row is as wide as the screen, every GIF in its own shape. [onEnd]: the last
/// row is near (ask for more). [light]: the lightest copies (mobile data).
class OcGifGrid extends StatelessWidget {
  const OcGifGrid({super.key, required this.gifs, required this.onPick, required this.label, this.onEnd, this.light = false, this.controller});

  final List<OcGif> gifs;
  final ValueChanged<OcGif> onPick;

  /// "GIF", for the ones without a title
  final String label;
  final VoidCallback? onEnd;
  final bool light;
  final ScrollController? controller;

  static const _height = 104.0, _gap = 4.0;
  static double _shape(OcGif g) => g.ratio.clamp(.55, 2.4);

  /// which ones share a row, in a place [width] wide, and how high it is
  static List<({int from, int to, double height})> rows(List<OcGif> gifs, double width) {
    final out = <({int from, int to, double height})>[];
    var from = 0, shapes = 0.0;
    for (var i = 0; i < gifs.length; i++) {
      shapes += _shape(gifs[i]);
      final room = width - _gap * (i - from);
      if (shapes * _height < room && i < gifs.length - 1) continue;
      out.add((from: from, to: i + 1, height: min(room / shapes, _height * 1.35)));
      from = i + 1;
      shapes = 0;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final list = rows(gifs, box.maxWidth - 2 * OcSpace.m);
          return ListView.builder(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(OcSpace.m, 0, OcSpace.m, OcSpace.s),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: list.length,
            itemBuilder: (context, i) {
              if (i >= list.length - 2 && onEnd != null) WidgetsBinding.instance.addPostFrameCallback((_) => onEnd!());
              final r = list[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: _gap),
                child: SizedBox(
                  height: r.height,
                  child: Row(children: [
                    for (var k = r.from; k < r.to; k++) ...[
                      if (k > r.from) const SizedBox(width: _gap),
                      SizedBox(width: _shape(gifs[k]) * r.height, height: r.height, child: _Tile(gifs[k], key: ValueKey(gifs[k].url), label: label, light: light, onTap: () => onPick(gifs[k]))),
                    ],
                  ]),
                ),
              );
            },
          );
        },
      );
}

class _Tile extends StatelessWidget {
  const _Tile(this.gif, {super.key, required this.label, required this.light, required this.onTap});

  final OcGif gif;
  final String label;
  final bool light;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.oc, blur = OcPhotoView.thumbImage(gif.preview);
    return OcPressable(
      onTap: onTap,
      label: gif.title.isEmpty ? label : gif.title,
      child: ClipRRect(
        borderRadius: OcShapes.r(8),
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: p.soft),
          if (blur != null) Image(image: blur, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
          _Moving(
            url: (light ? gif.tiny ?? gif.small : gif.small ?? gif.tiny) ?? gif.url,
            playing: !context.reduceMotion,
            failed: Icon(Icons.broken_image_outlined, color: p.inkSoft),
          ),
        ]),
      ),
    );
  }
}
