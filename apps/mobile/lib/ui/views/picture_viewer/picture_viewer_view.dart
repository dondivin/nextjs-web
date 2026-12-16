import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app.locator.dart';
import '../../../services/media_service.dart';
import '../../../services/toast_service.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// C9 Picture viewer: the picture full screen; pinch to zoom; closes with ✕, Back, or a drag down. The picture grows
/// from the bubble (same hero tag). [saveLabel]: a Save to phone button (not where the room turned saving off).
class PictureViewerView extends StatefulWidget {
  const PictureViewerView({super.key, required this.url, this.thumb, this.title, this.subtitle, this.caption, this.heroTag, this.saveLabel, this.savedLabel, this.saveFailedLabel});

  /// Save to phone: its label (null = no button), and the toasts
  final String? saveLabel, savedLabel, saveFailedLabel;

  final String url;
  final String? thumb;

  /// who sent it, when
  final String? title;
  final String? subtitle;
  final String? caption;
  final String? heroTag;

  @override
  State<PictureViewerView> createState() => _PictureViewerViewState();
}

class _PictureViewerViewState extends State<PictureViewerView> with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  double _drag = 0;

  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;
  bool _wasZoomed = false;

  /// double tap: in to 2.5x where the finger is, or back out
  late final AnimationController _zoomAnim;
  Offset _tap = Offset.zero;

  @override
  void initState() {
    super.initState();
    _zoomAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
    // (the swipe-down must switch off while zoomed: a zoom doesn't rebuild the page by itself)
    _zoom.addListener(() {
      if (_zoomed != _wasZoomed) setState(() => _wasZoomed = _zoomed);
    });
  }

  void _doubleTap() {
    final from = _zoom.value.clone();
    final Matrix4 to;
    if (_zoomed) {
      to = Matrix4.identity();
    } else {
      const s = 2.5;
      to = Matrix4.identity()
        ..translateByDouble(-_tap.dx * (s - 1), -_tap.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
    final tween = Matrix4Tween(begin: from, end: to).chain(CurveTween(curve: Curves.easeOutCubic));
    void tick() => _zoom.value = tween.evaluate(_zoomAnim);
    if (MediaQuery.disableAnimationsOf(context)) {
      _zoom.value = to;
      return;
    }
    _zoomAnim
      ..removeListener(tick)
      ..addListener(tick)
      ..forward(from: 0).whenComplete(() => _zoomAnim.removeListener(tick));
  }

  bool _saving = false;

  /// C9 Save to phone (the gallery asks for its own permission the first time)
  Future<void> _save() async {
    setState(() => _saving = true);
    final toast = locator<ToastService>();
    try {
      await locator<MediaService>().savePhoto(widget.url);
      if (widget.savedLabel != null) toast.show(widget.savedLabel!, kind: OcToastKind.ok);
    } catch (_) {
      if (widget.saveFailedLabel != null) toast.show(widget.saveFailedLabel!, kind: OcToastKind.bad);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _zoomAnim.dispose();
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final blur = OcPhotoView.thumbImage(widget.thumb);
    Widget img = widget.url.startsWith('file:')
        ? Image.file(
            File.fromUri(Uri.parse(widget.url)),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
          )
        : Image.network(
            widget.url,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : Stack(alignment: Alignment.center, children: [if (blur != null) Image(image: blur, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()), const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)]),
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
          );
    if (widget.heroTag != null) img = Hero(tag: widget.heroTag!, flightShuttleBuilder: (_, _, _, _, _) => OcPhotoView.flightOf(widget.url), child: img);
    final fade = (1 - (_drag.abs() / 300)).clamp(.3, 1.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black.withValues(alpha: fade),
        body: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onDoubleTapDown: (d) => _tap = d.localPosition,
              onDoubleTap: _doubleTap,
              onVerticalDragUpdate: _zoomed ? null : (d) => setState(() => _drag += d.delta.dy),
              onVerticalDragEnd: _zoomed
                  ? null
                  : (_) {
                      if (_drag.abs() > 120) {
                        Navigator.of(context).maybePop();
                      } else {
                        setState(() => _drag = 0);
                      }
                    },
              child: Transform.translate(
                offset: Offset(0, _drag),
                child: InteractiveViewer(transformationController: _zoom, minScale: 1, maxScale: 5, child: Center(child: img)),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.l, 0),
              child: Row(children: [
                IconButton(tooltip: MaterialLocalizations.of(context).closeButtonTooltip, onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                const SizedBox(width: OcSpace.s),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (widget.title != null) Text(widget.title!, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: Colors.white)),
                    if (widget.subtitle != null) Text(widget.subtitle!, style: OcType.meta.copyWith(color: Colors.white70)),
                  ]),
                ),
                if (widget.saveLabel != null)
                  IconButton(
                    key: const Key('picture-save'),
                    tooltip: widget.saveLabel,
                    onPressed: _saving ? null : _save,
                    icon: _saving ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.download_rounded, color: Colors.white),
                  ),
              ]),
            ),
          ),
          if (widget.caption != null && widget.caption!.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(padding: const EdgeInsets.all(OcSpace.xl), child: Text(widget.caption!, style: OcType.message.copyWith(color: Colors.white))),
              ),
            ),
        ]),
      ),
    );
  }
}
