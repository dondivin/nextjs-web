import 'dart:math';

import 'package:flutter/material.dart';

import '../../../models/place.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/picture_service.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_page_note.dart';
import 'oc_sections.dart';

/// Where a map looks: the place in its middle and how close. The page holds it; the map moves it, and follows it.
class OcMapEye extends ChangeNotifier {
  OcMapEye({OcPlace? at, double zoom = 2}) : _at = at == null ? const Offset(.53, .47) : flat(at), _zoom = zoom;

  /// a street and its corners
  static const near = 16.5;
  static const _edge = 85.0511;

  /// the world as a square from 0 to 1 (Web Mercator, like every map service)
  static Offset flat(OcPlace p) {
    final s = sin(p.lat.clamp(-_edge, _edge) * pi / 180);
    return Offset(p.lng / 360 + .5, .5 - log((1 + s) / (1 - s)) / (4 * pi));
  }

  /// the place at [o] of that square
  static OcPlace placeAt(Offset o) {
    final y = pi * (1 - 2 * o.dy);
    return OcPlace.parse({'lat': atan((exp(y) - exp(-y)) / 2) * 180 / pi, 'lng': o.dx * 360 - 180})!;
  }

  /// how many points one metre is, at [lat] and [zoom]
  static double metre(double lat, double zoom) => 256 * pow(2, zoom) / (40075016.7 * cos(lat.clamp(-_edge, _edge) * pi / 180));

  Offset _at;
  double _zoom;
  (Offset, double)? _goal;

  Offset get at => _at;
  double get zoom => _zoom;
  OcPlace get place => placeAt(_at);

  /// glide to [p]
  void go(OcPlace p, {double zoom = near}) {
    _goal = (flat(p), zoom);
    notifyListeners();
  }

  void _set(Offset at, double zoom) {
    _at = Offset(at.dx % 1, at.dy.clamp(0, 1 - 1e-9));
    _zoom = zoom;
    notifyListeners();
  }
}

/// A map, made of the square pictures of [source] (`config.maps`), which this phone loads itself and keeps. Its credit is always on it.
/// Moved with a finger, closer with two or a double tap. [OcMap.still]: a picture of [size] with the pin on [pin], in a message.
class OcMap extends StatefulWidget {
  const OcMap({super.key, required this.eye, required this.source, required this.label, this.pin, this.me, this.aim = false, this.onMove, this.onMoved, this.onCredit}) : size = null;

  const OcMap.still({super.key, required this.source, required this.label, required OcPlace this.pin, required Size this.size})
      : eye = null, me = null, aim = false, onMove = null, onMoved = null, onCredit = null;

  /// null: a still picture
  final OcMapEye? eye;
  final Size? size;
  final ApiConfigMaps source;

  /// for screen readers
  final String label;

  /// the pin stands on this place
  final OcPlace? pin;

  /// where I am: a dot, and a circle as wide as the phone is unsure
  final OcPlace? me;

  /// the pin stays in the middle, over what is picked
  final bool aim;

  /// a finger starts to move the map; it lies still again
  final VoidCallback? onMove, onMoved, onCredit;

  @override
  State<OcMap> createState() => _OcMapState();
}

class _OcMapState extends State<OcMap> with SingleTickerProviderStateMixin {
  AnimationController? _c;
  AnimationController get _glide => _c ??= AnimationController(vsync: this)..addListener(_step);
  late OcMapEye _eye = widget.eye ?? OcMapEye(at: widget.pin, zoom: OcMapEye.near - 1);
  (Offset, double, Offset, double) _way = (Offset.zero, 0, Offset.zero, 0);
  double _startZoom = 0;
  bool _held = false;
  Size _size = Size.zero;

  bool get _still => widget.eye == null;
  double get _most => widget.source.zoom.toDouble();
  static const _least = 2.0;

  @override
  void initState() {
    super.initState();
    _eye.addListener(_asked);
    WidgetsBinding.instance.addPostFrameCallback((_) => _asked());
  }

  @override
  void didUpdateWidget(OcMap old) {
    super.didUpdateWidget(old);
    if (_still ? old.pin?.lat != widget.pin?.lat || old.pin?.lng != widget.pin?.lng : old.eye != widget.eye) {
      _eye.removeListener(_asked);
      if (old.eye == null) _eye.dispose();
      _eye = widget.eye ?? OcMapEye(at: widget.pin, zoom: OcMapEye.near - 1);
      _eye.addListener(_asked);
    }
  }

  @override
  void dispose() {
    _eye.removeListener(_asked);
    if (_still) _eye.dispose();
    _c?.dispose();
    super.dispose();
  }

  /// the page wants it somewhere else
  void _asked() {
    final goal = _eye._goal;
    if (goal == null || !mounted) return;
    _eye._goal = null;
    final zoom = goal.$2.clamp(_least, _most), far = (goal.$1 - _eye.at).distance * 256 * pow(2, min(zoom, _eye.zoom)) > 3000;
    // (over half the world there is nothing to see on the way)
    far || context.reduceMotion ? _eye._set(goal.$1, zoom) : _go(goal.$1, zoom, const Duration(milliseconds: 450));
  }

  TickerFuture _go(Offset at, double zoom, Duration time) {
    _way = (_eye.at, _eye.zoom, at, zoom);
    _glide.duration = time;
    return _glide.forward(from: 0);
  }

  void _step() {
    final t = Curves.easeOutCubic.transform(_glide.value);
    final (a, za, b, zb) = _way;
    _eye._set(Offset.lerp(a, b, t)!, za + (zb - za) * t);
  }

  double get _world => 256 * pow(2, _eye.zoom).toDouble();

  void _start(ScaleStartDetails d) {
    _c?.stop();
    _startZoom = _eye.zoom;
    if (!_held) widget.onMove?.call();
    _held = true;
  }

  void _update(ScaleUpdateDetails d) {
    final from = _world, zoom = d.pointerCount < 2 ? _eye.zoom : (_startZoom + log(d.scale) / ln2).clamp(_least, _most), to = 256 * pow(2, zoom);
    // (what is under the fingers stays there)
    final f = d.localFocalPoint - _size.center(Offset.zero);
    _eye._set(_eye.at - d.focalPointDelta / from + f / from - f / to.toDouble(), zoom);
  }

  Future<void> _end(ScaleEndDetails d) async {
    if (d.pointerCount > 0) return;
    _held = false;
    final v = d.velocity.pixelsPerSecond;
    if (v.distance > 250 && !context.reduceMotion) {
      final at = _eye.at - v * .16 / _world;
      await _go(Offset(at.dx, at.dy.clamp(0, 1)), _eye.zoom, const Duration(milliseconds: 420)).orCancel.catchError((_) {});
    }
    if (mounted && !_held && _c?.isAnimating != true) widget.onMoved?.call();
  }

  /// closer, on the pin when there is one in the middle: what is picked stays
  void _closer(Offset? tap) {
    final zoom = min(_eye.zoom + 1, _most), f = widget.aim || tap == null ? Offset.zero : tap - _size.center(Offset.zero);
    _go(_eye.at + f / _world - f / (256 * pow(2, zoom)).toDouble(), zoom, context.motion(const Duration(milliseconds: 250)));
  }

  Offset? _tap;

  @override
  Widget build(BuildContext context) {
    if (widget.size case final s?) return Semantics(image: true, label: widget.label, excludeSemantics: true, child: SizedBox.fromSize(size: s, child: _map(s)));
    return LayoutBuilder(builder: (context, c) {
      _size = c.biggest;
      return Semantics(
        image: true,
        label: widget.label,
        child: Stack(fit: StackFit.expand, children: [
          ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: _start,
              onScaleUpdate: _update,
              onScaleEnd: _end,
              onDoubleTapDown: (d) => _tap = d.localPosition,
              onDoubleTap: () => _closer(_tap),
              child: ListenableBuilder(listenable: _eye, builder: (context, _) => _map(_size)),
            ),
          ),
          if (widget.onCredit != null) Positioned(left: 0, bottom: 0, child: _credit(OcType.tiny)),
        ]),
      );
    });
  }

  Widget _map(Size size) {
    final p = context.oc, sharp = widget.source.url.contains('{r}') && MediaQuery.devicePixelRatioOf(context) > 1.3;
    // (the pictures are 256 points: a bit smaller on the screen they are sharp there too, and their words can still be read)
    final level = (sharp ? _eye.zoom.round() : (_eye.zoom + .5).round()).clamp(0, widget.source.zoom);
    Widget map = Stack(clipBehavior: Clip.hardEdge, children: [
      // what was there before, larger, until the close pictures have come
      if (!_still && level > 3) ..._tiles(size, level - 2, sharp),
      ..._tiles(size, level, sharp),
    ]);
    if (p.dark) map = ColorFiltered(colorFilter: _night, child: map);
    return ColoredBox(
      color: p.soft,
      child: Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
        map,
        if (widget.me case final me?) ..._me(size, me),
        if (widget.pin case final pin?) _pin(_spot(size, OcMapEye.flat(pin)), false),
        if (widget.aim) _pin(size.center(Offset.zero), _held),
        if (widget.onCredit == null) Positioned(left: 0, bottom: 0, child: _credit(OcType.badge.copyWith(fontWeight: FontWeight.w500))),
      ]),
    );
  }

  /// colours turned over, but each keeps its own (water stays blue)
  static const _night = ColorFilter.matrix([.52, -1.29, -.13, 0, 247, -.38, -.39, -.13, 0, 247, -.38, -1.29, .77, 0, 247, 0, 0, 0, 1, 0]);

  List<Widget> _tiles(Size size, int level, bool sharp) {
    final n = 1 << level, side = _world / n, left = _eye.at.dx * _world - size.width / 2, top = _eye.at.dy * _world - size.height / 2;
    return [
      for (var y = max(0, (top / side).floor()); y <= min(n - 1, ((top + size.height) / side).floor()); y++)
        for (var x = (left / side).floor(); x <= ((left + size.width) / side).floor(); x++)
          Positioned.fromRect(
            key: ValueKey((level, x, y)),
            // (whole points: no thin lines between them)
            rect: Rect.fromLTRB((x * side - left).floorToDouble(), (y * side - top).floorToDouble(), ((x + 1) * side - left).floorToDouble(), ((y + 1) * side - top).floorToDouble()),
            child: Image(
              image: OcKeptPicture(
                widget.source.url.replaceAll('{z}', '$level').replaceAll('{x}', '${x % n}').replaceAll('{y}', '$y').replaceAll('{r}', sharp ? '@2x' : ''),
                side: 512,
              ),
              fit: BoxFit.fill,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),   // (no network: the pin and the name still say it)
              frameBuilder: (context, child, frame, atOnce) => atOnce ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: context.motion(OcMotion.colour), child: child),
            ),
          ),
    ];
  }

  /// where [flat] is on the screen (the shorter way around the world)
  Offset _spot(Size size, Offset flat) {
    final d = flat - _eye.at;
    return size.center(Offset.zero) + Offset(d.dx - d.dx.roundToDouble(), d.dy) * _world;
  }

  static const _pinSize = 46.0;

  /// its point is on [at]; [up]: lifted while the map moves under it
  Widget _pin(Offset at, bool up) => Positioned(
        left: at.dx - _pinSize / 2,
        top: at.dy - _pinSize * 22 / 24,
        child: IgnorePointer(
          child: AnimatedSlide(
            offset: Offset(0, up ? -.22 : 0),
            duration: context.motion(OcMotion.colour),
            curve: Curves.easeOut,
            child: Icon(Icons.location_on_rounded, size: _pinSize, color: context.oc.action, shadows: const [Shadow(color: Color(0x59000000), blurRadius: 8, offset: Offset(0, 2))]),
          ),
        ),
      );

  List<Widget> _me(Size size, OcPlace me) {
    final at = _spot(size, OcMapEye.flat(me)), r = min((me.acc ?? 0) * OcMapEye.metre(me.lat, _eye.zoom), 2000.0);
    const blue = Color(0xFF2F7DF6);
    Widget round(double r, BoxDecoration d) => Positioned(left: at.dx - r, top: at.dy - r, width: r * 2, height: r * 2, child: IgnorePointer(child: DecoratedBox(decoration: d)));
    return [
      if (r > 12) round(r, BoxDecoration(shape: BoxShape.circle, color: blue.withValues(alpha: .14))),
      round(9, BoxDecoration(shape: BoxShape.circle, color: blue, border: Border.all(color: Colors.white, width: 3), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4)])),
    ];
  }

  /// who made the map: always to be read, never under something else
  Widget _credit(TextStyle style) {
    final text = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: const Color(0xCCFFFFFF),
      child: Text(widget.source.credit, maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: style.copyWith(color: const Color(0xFF333333))),
    );
    return widget.onCredit == null ? text : Semantics(link: true, child: GestureDetector(key: const Key('map-credit'), behavior: HitTestBehavior.opaque, onTap: widget.onCredit, child: Padding(padding: const EdgeInsets.only(top: 20, right: 20), child: text)));
  }
}

/// A page that is mostly a map: its header, maybe a search under it, the map as large as it can be, and what to do below.
class OcMapPage extends StatelessWidget {
  const OcMapPage({super.key, required this.header, required this.map, required this.below, this.search});

  final Widget header, map;
  final Widget? search;

  /// the lines and buttons under the map (they scroll when there is no room: a small phone with the keyboard)
  final List<Widget> below;

  @override
  Widget build(BuildContext context) => OcPageNotes(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: OcBackground(
            child: SafeArea(
              child: Column(children: [
                header,
                if (search != null) Padding(padding: const EdgeInsets.fromLTRB(OcSpace.screen, 0, OcSpace.screen, OcSpace.m), child: search),
                const OcPageNoteSlot(padding: EdgeInsets.fromLTRB(OcSpace.screen, 0, OcSpace.screen, OcSpace.s)),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Column(children: [
                      Expanded(child: map),
                      if (below.isNotEmpty)
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: c.maxHeight * .8),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.m, OcSpace.screen, OcSpace.m),
                            child: OcSections(children: below, builder: (_, pieces) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: pieces)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}
