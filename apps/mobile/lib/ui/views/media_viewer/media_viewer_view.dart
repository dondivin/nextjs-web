import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../app/app.locator.dart';
import '../../../services/media_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_media_source.dart';
import '../../common/oc_media_spots.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// C9 The photos and videos of a chat, full screen. The one tapped grows out of its bubble; a slide to the side goes to the
/// others, and the chat behind goes along; ✕, Back or a drag up or down closes, and the one on screen flies back to its own
/// place in the chat (its bubble is empty meanwhile). Pinch or double tap to zoom; a tap hides the bars.
class MediaViewerView extends StatefulWidget {
  const MediaViewerView({super.key, required this.gallery, required this.start});

  final OcGallery gallery;

  /// the id of the one that was tapped; a video plays at once
  final String start;

  @override
  State<MediaViewerView> createState() => _MediaViewerViewState();
}

class _MediaViewerViewState extends State<MediaViewerView> with TickerProviderStateMixin {
  OcGallery get g => widget.gallery;
  late List<OcShot> _shots = g.shots;
  late String _id = widget.start;
  late final _pages = PageController(initialPage: math.max(0, _shots.indexWhere((s) => s.id == widget.start)));
  OcShot get _shot => _shots.firstWhere((s) => s.id == _id, orElse: () => _last);
  late OcShot _last = _shots.firstWhere((s) => s.id == widget.start, orElse: () => _shots.first);

  // ---- opening and closing: driven by the page's own animation (so Back does the same) ----
  Animation<double>? _route;
  OcSpot? _from, _to;

  /// closing: where the picture is when it starts, how dark it is behind, and how far the page had opened
  Rect? _held;
  double _heldBack = 1, _heldAt = 1;
  bool get _closing => _held != null;

  // ---- the finger ----
  Offset _drag = Offset.zero, _dragFrom = Offset.zero;
  late final _snap = AnimationController(vsync: this, duration: OcMotion.pop);
  int _fingers = 0;
  bool _bars = true;

  // ---- zoom ----
  final _zoom = TransformationController();
  late final _zooming = AnimationController(vsync: this, duration: OcMotion.pop);
  Matrix4Tween? _zoomTween;
  Offset _tap = Offset.zero;
  bool _zoomed = false;

  /// the video on screen, once it is there; [_at]: where a photo brought here is
  VideoPlayerController? _video;
  String? _videoOf;
  bool _rolls = false;   // (it really moves: until then its picture stays, never black)
  final _failed = <String>{};
  final _at = <String, String>{};
  final _asked = <String>{};
  bool _saving = false;

  /// the one just saved: its button is a tick for a moment
  String? _saved;
  Timer? _savedTimer;

  @override
  void initState() {
    super.initState();
    g.addListener(_changed);
    _zoom.addListener(() {
      final z = _zoom.value.getMaxScaleOnAxis() > 1.01;
      if (z != _zoomed) setState(() => _zoomed = z);
    });
    _zooming.addListener(() {
      final t = _zoomTween;
      if (t != null) _zoom.value = t.transform(OcMotion.curve.transform(_zooming.value));
    });
    _snap.addListener(() => setState(() => _drag = Offset.lerp(_dragFrom, Offset.zero, OcMotion.curve.transform(_snap.value))!));
    _from = g.spots.find(widget.start);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      g.spots.hidden.value = _id;
      unawaited(_arrived(open: true));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = ModalRoute.of(context)?.animation;
    if (r == _route) return;
    _route?.removeStatusListener(_status);
    _route = r?..addStatusListener(_status);
  }

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.reverse && !_closing) {
      _video?.pause();
      final size = MediaQuery.sizeOf(context);
      final now = _route!.value;
      setState(() {
        _to = g.spots.find(_id);
        _held = _shownAt(size, now);
        _heldBack = _back(size) * _opened(now);
        _heldAt = now;
        _snap.stop();
      });
    }
    if (s == AnimationStatus.dismissed) g.spots.hidden.value = null;   // (its bubble shows it from the frame this page is gone)
    if (s == AnimationStatus.completed) setState(() => _held = null);
  }

  @override
  void dispose() {
    g.removeListener(_changed);
    _savedTimer?.cancel();
    _route?.removeStatusListener(_status);
    final hidden = g.spots.hidden;
    if (hidden.value != null) WidgetsBinding.instance.addPostFrameCallback((_) => hidden.value = null);
    _video?.dispose();
    _snap.dispose();
    _zooming.dispose();
    _zoom.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  /// messages came, went or changed: the one on screen stays on screen
  void _changed() {
    if (!mounted) return;
    final next = g.shots, at = next.indexWhere((s) => s.id == _id);
    if (at < 0) {
      if (!_closing) _close();   // (it was deleted)
      return;
    }
    final before = _shots.indexWhere((s) => s.id == _id);
    setState(() {
      _shots = next;
      _last = next[at];
    });
    if (at != before && _pages.hasClients) _pages.jumpToPage(at);
  }

  void _turned(int i) {
    if (i >= _shots.length || _shots[i].id == _id) return;
    _zooming.stop();
    _zoom.value = Matrix4.identity();
    setState(() {
      _last = _shots[i];
      _id = _last.id;
      _dropVideo();
    });
    g.spots.hidden.value = _id;
    unawaited(_arrived());
  }

  /// at a new one: the page behind goes there (it is at the first one already), what is needed is brought, and the older ones
  /// after it
  Future<void> _arrived({bool open = false}) async {
    final s = _shot;
    if (!open) g.show(s.id);
    if (s.video) {
      if (open) unawaited(_play(s));
    } else if (s.url == null) {
      unawaited(_bring(s));
    }
    final at = _shots.indexWhere((x) => x.id == s.id);
    if (g.more && at >= _shots.length - 3) await g.older();
  }

  Future<void> _bring(OcShot s) async {
    if (!_asked.add(s.id)) return;
    _failed.remove(s.id);
    try {
      final at = await g.bring(s);
      if (at != null) _at[s.id] = at;
    } catch (_) {
      _failed.add(s.id);
    }
    _asked.remove(s.id);
    if (mounted) setState(() {});
  }

  void _dropVideo() {
    final v = _video;
    _video = null;
    _videoOf = null;
    _rolls = false;
    if (v != null) WidgetsBinding.instance.addPostFrameCallback((_) => v.dispose());
  }

  Future<void> _play(OcShot s) async {
    if (_videoOf == s.id) return;
    setState(() {
      _videoOf = s.id;
      _failed.remove(s.id);
    });
    String? path;
    try {
      path = await g.bring(s);
    } catch (_) {
      _failed.add(s.id);
    }
    if (!mounted || _videoOf != s.id) return;
    if (path == null) return setState(() => _videoOf = null);
    final v = VideoPlayerController.file(File(path));
    try {
      await v.initialize();
    } catch (_) {
      unawaited(v.dispose());
      if (mounted && _videoOf == s.id) {
        setState(() {
          _failed.add(s.id);
          _videoOf = null;
        });
      }
      return;
    }
    if (!mounted || _videoOf != s.id) return unawaited(v.dispose());
    setState(() {
      _video = v;
      _at[s.id] = path!;
    });
    v.addListener(() {
      if (mounted && _video == v && !_rolls && v.value.position > Duration.zero) setState(() => _rolls = true);
    });
    if (!_closing) unawaited(v.play());
  }

  Future<void> _save() async {
    final s = _shot, notes = locator<PageNoteService>(), media = locator<MediaService>();
    setState(() => _saving = true);
    try {
      final at = _at[s.id] ?? s.url ?? await g.bring(s);
      if (at == null) return;
      await (s.video ? media.saveVideo(at) : media.savePhoto(at));
      if (!mounted) return;
      setState(() => _saved = s.id);
      _savedTimer?.cancel();
      _savedTimer = Timer(const Duration(seconds: 2), () => setState(() => _saved = null));
    } catch (_) {
      if (mounted) setState(() => _bars = true);
      if (g.saveFailedLabel != null) notes.say(g.saveFailedLabel!);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---- where the picture is ----
  /// all of it, in the middle of the screen
  Rect _whole(Size screen) {
    final s = _shot;
    final ratio = _video != null && _videoOf == _id ? _video!.value.aspectRatio : s.width > 0 && s.height > 0 ? s.width / s.height : screen.aspectRatio;
    final w = math.min(screen.width, screen.height * ratio);
    return Rect.fromCenter(center: screen.center(Offset.zero), width: w, height: w / ratio);
  }

  /// under the finger: it goes along, and gets smaller the further it is pulled
  double _shrink(Size screen) => 1 - (_drag.dy.abs() / screen.height).clamp(0.0, 1.0) * .45;
  double _back(Size screen) => 1 - (_drag.dy.abs() / (screen.height * .4)).clamp(0.0, 1.0) * .85;

  double _opened(double t) => _route == null ? 1 : OcMotion.curve.transform(t.clamp(0.0, 1.0));

  Rect _pulled(Size screen) {
    final whole = _whole(screen);
    if (_zoomed) return MatrixUtils.transformRect(_zoom.value, whole);
    return Rect.fromCenter(center: whole.center + _drag, width: whole.width * _shrink(screen), height: whole.height * _shrink(screen));
  }

  Rect _shownAt(Size screen, double t) {
    final from = _from, to = _pulled(screen);
    if (t >= 1) return to;
    return from == null ? Rect.fromCenter(center: to.center, width: to.width * (.9 + .1 * _opened(t)), height: to.height * (.9 + .1 * _opened(t))) : Rect.lerp(from.box, to, _opened(t))!;
  }

  void _doubleTap() {
    final Matrix4 to;
    if (_zoomed) {
      to = Matrix4.identity();
    } else {
      const s = 2.5;
      to = Matrix4.identity()
        ..translateByDouble(-_tap.dx * (s - 1), -_tap.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
    if (context.reduceMotion) {
      _zoom.value = to;
      return;
    }
    _zoomTween = Matrix4Tween(begin: _zoom.value.clone(), end: to);
    _zooming.forward(from: 0);
  }

  void _letGo(DragEndDetails d) {
    if (_drag.dy.abs() > 100 || d.velocity.pixelsPerSecond.dy.abs() > 700) return _close();
    _dragFrom = _drag;
    if (context.reduceMotion) {
      setState(() => _drag = Offset.zero);
    } else {
      _snap.forward(from: 0);
    }
  }

  // ---- the screen ----
  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context), route = _route;
    return OcPageNotes(child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: route ?? kAlwaysCompleteAnimation,
          builder: (context, pages) {
            final t = route?.value ?? 1.0, moving = _closing || t < 1;
            final gone = _closing ? OcMotion.curve.transform((1 - t / math.max(_heldAt, .01)).clamp(0.0, 1.0)) : 0.0;
            final dark = _closing ? _heldBack * (1 - gone) : _opened(t) * _back(screen);
            // (they come once the picture is nearly there: not over the bars of the page behind)
            final bars = _bars && !_closing ? (t * 2.5 - 1.5).clamp(0.0, 1.0) * (_drag == Offset.zero ? 1.0 : (1 - _drag.dy.abs() / 80).clamp(0.0, 1.0)) : 0.0;
            return Stack(children: [
              Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: dark))),
              // (the pages stay where they are, unseen, while the picture flies)
              Positioned.fill(child: Offstage(offstage: moving, child: pages)),
              if (moving) Positioned.fill(child: IgnorePointer(child: _flight(screen, t, gone))),
              Positioned.fill(child: IgnorePointer(ignoring: bars < .5, child: AnimatedOpacity(opacity: bars, duration: moving || _drag != Offset.zero ? Duration.zero : context.motion(OcMotion.swap), child: _chrome()))),
            ]);
          },
          child: _gallery(screen),
        ),
      ),
    ));
  }

  /// the picture between its bubble and the whole screen: cut like the bubble there, and never over the bars around the chat
  Widget _flight(Size screen, double t, double gone) {
    final spot = _closing ? _to : _from, all = Offset.zero & screen;
    final Rect at, view;
    final BorderRadius corners;
    var seen = 1.0;
    if (_closing) {
      final held = _held!;
      if (spot == null) {
        at = Rect.fromCenter(center: held.center, width: held.width * (1 - .12 * gone), height: held.height * (1 - .12 * gone));
        seen = 1 - gone;
        view = all;
        corners = BorderRadius.zero;
      } else {
        at = Rect.lerp(held, spot.box, gone)!;
        view = Rect.lerp(all, spot.view.intersect(all), gone)!;
        corners = BorderRadius.lerp(BorderRadius.zero, spot.corners, gone)!;
      }
    } else {
      final o = _opened(t);
      at = _shownAt(screen, t);
      if (spot == null) seen = o;
      view = spot == null ? all : Rect.lerp(spot.view.intersect(all), all, o)!;
      corners = spot == null ? BorderRadius.zero : BorderRadius.lerp(spot.corners, BorderRadius.zero, o)!;
    }
    return ClipRect(
      clipper: _View(view),
      child: Opacity(
        opacity: seen,
        child: Stack(children: [
          Positioned.fromRect(rect: at, child: ClipRRect(key: const Key('viewer-flight'), borderRadius: corners, child: _picture(_shot, BoxFit.cover))),
        ]),
      ),
    );
  }

  /// the photo, or the video's frame of now
  Widget _picture(OcShot s, BoxFit fit) {
    final small = OcPhotoView.thumbImage(s.thumb), v = _video, url = s.video ? null : _at[s.id] ?? s.url;
    return Stack(fit: StackFit.expand, children: [
      if (small != null) Image(image: small, fit: fit, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink()),
      if (url != null)
        Image(
          image: OcMediaSource.image(url),
          fit: fit,
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, sync) => sync ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: context.motion(OcMotion.swap), child: child),
          loadingBuilder: (_, child, now) => now == null || s.sharp
              ? child
              : Stack(fit: StackFit.expand, children: [child, Center(child: OcRing(part: now.expectedTotalBytes == null ? null : now.cumulativeBytesLoaded / now.expectedTotalBytes!))]),
          errorBuilder: (_, _, _) => small != null ? const SizedBox.shrink() : const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)),
        ),
      if (s.video && v != null && _videoOf == s.id)
        AnimatedOpacity(
          opacity: _rolls ? 1 : 0,
          duration: context.motion(OcMotion.swap),
          child: FittedBox(fit: fit, clipBehavior: Clip.hardEdge, child: SizedBox(width: v.value.size.width, height: v.value.size.height, child: VideoPlayer(v))),
        ),
    ]);
  }

  Widget _gallery(Size screen) {
    const gap = 16.0;   // (between two of them, while sliding)
    final free = !_zoomed && _fingers < 2 && _drag == Offset.zero;
    return Listener(
      onPointerDown: (_) => _count(1),
      onPointerUp: (_) => _count(-1),
      onPointerCancel: (_) => _count(-1),
      child: OverflowBox(
        maxWidth: screen.width + gap,
        child: SizedBox(
          width: screen.width + gap,
          child: PageView.builder(
            controller: _pages,
            reverse: true,   // (older ones are on the left, as they are higher up in the chat)
            physics: free ? const PageScrollPhysics(parent: BouncingScrollPhysics()) : const NeverScrollableScrollPhysics(),
            onPageChanged: _turned,
            itemCount: _shots.length,
            findChildIndexCallback: (key) {
              final at = _shots.indexWhere((s) => ValueKey(s.id) == key);
              return at < 0 ? null : at;
            },
            itemBuilder: (context, i) => Padding(key: ValueKey(_shots[i].id), padding: const EdgeInsets.symmetric(horizontal: gap / 2), child: _page(_shots[i], screen)),
          ),
        ),
      ),
    );
  }

  void _count(int by) {
    final before = _fingers;
    _fingers = math.max(0, _fingers + by);
    if ((before < 2) != (_fingers < 2)) setState(() {});
  }

  Widget _page(OcShot s, Size screen) {
    final here = s.id == _id;
    Widget body = Center(child: s.width > 0 && s.height > 0 || (s.video && here && _video != null) ? AspectRatio(aspectRatio: here && s.video && _video != null ? _video!.value.aspectRatio : s.width / s.height, child: _picture(s, BoxFit.contain)) : SizedBox.expand(child: _picture(s, BoxFit.contain)));
    if (here && !s.video) {
      // (not zoomed, one finger is for sliding and closing: the zoom waits for two, or it would take a quick flick)
      body = MediaQuery(
        data: MediaQuery.of(context).copyWith(gestureSettings: _zoomed ? MediaQuery.gestureSettingsOf(context) : const DeviceGestureSettings(touchSlop: 1e6)),
        child: InteractiveViewer(transformationController: _zoom, minScale: 1, maxScale: 5, child: body),
      );
    }
    final playing = here && s.video && _video != null;
    return GestureDetector(
      key: here ? const Key('viewer-page') : null,
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _bars = !_bars),
      onDoubleTapDown: s.video ? null : (d) => _tap = d.localPosition,
      onDoubleTap: s.video ? null : _doubleTap,
      onVerticalDragStart: _zoomed || _fingers > 1 ? null : (d) {
        _snap.stop();
        _dragFrom = d.globalPosition - _drag;
      },
      onVerticalDragUpdate: _zoomed || _fingers > 1 ? null : (d) => setState(() => _drag = d.globalPosition - _dragFrom),
      onVerticalDragEnd: _zoomed ? null : _letGo,
      onVerticalDragCancel: _zoomed ? null : () => _drag == Offset.zero ? null : _letGo(DragEndDetails()),
      // (its ring goes along with it under the finger)
      child: Transform.translate(
        offset: here ? _drag : Offset.zero,
        child: Transform.scale(
          scale: here ? _shrink(screen) : 1,
          child: Stack(fit: StackFit.expand, children: [
        body,
        if (!playing)
          Center(
            child: _failed.contains(s.id)
                ? GestureDetector(
                    key: const Key('viewer-again'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => unawaited(s.video ? _play(s) : _bring(s)),
                    child: Padding(
                      padding: const EdgeInsets.all(OcSpace.xl),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const OcRing.still(size: 64, child: Icon(Icons.refresh_rounded, color: Colors.white, size: 34)),
                        if (g.failedLabel != null) ...[const SizedBox(height: OcSpace.m), Text(g.failedLabel!, textAlign: TextAlign.center, style: OcType.body.copyWith(color: Colors.white))],
                      ]),
                    ),
                  )
                : OcMovingMark(
                    moving: g.moving(s),
                    size: 64,
                    idle: !s.video || (here && _videoOf == s.id)
                        ? null
                        : Semantics(
                            button: true,
                            label: g.playLabel,
                            child: GestureDetector(key: const Key('viewer-play'), onTap: () => unawaited(_play(s)), child: const OcRing.still(size: 64, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40))),
                          ),
                  ),
          ),
          ]),
        ),
      ),
    );
  }

  /// who and when at the top, what was written and the video's bar at the bottom
  Widget _chrome() {
    final s = _shot, v = _videoOf == s.id ? _video : null, words = s.caption?.trim() ?? '';
    const shade = Color(0x99000000);
    return Column(children: [
      DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [shade, Color(0x00000000)])),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.s, OcSpace.l),
            child: Row(children: [
              IconButton(tooltip: g.closeLabel, onPressed: _close, icon: const Icon(Icons.close_rounded, color: Colors.white)),
              const SizedBox(width: OcSpace.s),
              Expanded(
                child: OcChange(
                  value: s.id,
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (s.title != null) Text(s.title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: Colors.white)),
                    if (s.subtitle != null) Text(s.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: Colors.white70)),
                  ]),
                ),
              ),
              if (s.canSave && g.saveLabel != null)
                IconButton(
                  key: const Key('viewer-save'),
                  tooltip: _saved == s.id ? g.savedLabel ?? g.saveLabel : g.saveLabel,
                  onPressed: _saving ? null : _save,
                  icon: OcChange.pop(
                    value: (_saving, _saved == s.id),
                    child: _saving ? const OcRing(part: null, size: 24, back: Colors.transparent) : Icon(_saved == s.id ? Icons.check_rounded : Icons.download_rounded, color: Colors.white),
                  ),
                ),
            ]),
          ),
        ),
      ),
      const Spacer(),
      const OcPageNoteSlot(night: true),
      if (words.isNotEmpty || s.video)
        DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [shade, Color(0x00000000)])),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.xl, OcSpace.l, OcSpace.m),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (words.isNotEmpty)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .3),
                    child: SingleChildScrollView(child: Text(words, style: OcType.message.copyWith(color: Colors.white))),
                  ),
                if (v != null) _VideoBar(v) else if (s.video) Center(child: Padding(padding: const EdgeInsets.all(OcSpace.s), child: OcMovingText(moving: g.moving(s), idle: s.length, style: OcType.meta.copyWith(color: Colors.white)))),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _View extends CustomClipper<Rect> {
  const _View(this.view);
  final Rect view;
  @override
  Rect getClip(Size size) => view;
  @override
  bool shouldReclip(_View old) => old.view != view;
}

/// Play or pause, where the video is, and its length; a drag on the line goes elsewhere.
class _VideoBar extends StatelessWidget {
  const _VideoBar(this.c);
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
            IconButton(key: const Key('video-toggle'), onPressed: _toggle, icon: OcChange.pop(value: v.isPlaying, child: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 30))),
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
