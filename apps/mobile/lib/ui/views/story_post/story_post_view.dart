import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';
import 'package:video_player/video_player.dart';

import '../emoji_tray/emoji_tray.dart';
import '../../../services/api/generated/api_client.g.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../models/photo_edit.dart' show OcCrop;
import '../../../services/transfer_service.dart';
import '../../../utils/gradient.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'story_layers.dart';
import 'story_post_viewmodel.dart';

/// The story editor, full screen and dark like WhatsApp and Telegram.
///  - Text: typed big on a colour; "Aa" changes the font, the palette the colour.
///  - Photo / video: on the top right, emoji stickers, text, the pen and (photos) a quarter turn. What is put on it is
///    dragged, pinched bigger or smaller and turned with two fingers; dropped on the bin it goes. A tap on a text
///    changes it.
///  - Under it: the caption, the settings pill (who sees it · how long) and the send button.
/// Its tools move like the photo editor's (widgets/common/oc_edit_motion.dart).
class StoryPostView extends StackedView<StoryPostViewModel> {
  const StoryPostView({super.key, this.start = OcStoryStart.text});

  final OcStoryStart start;

  @override
  Widget builder(BuildContext context, StoryPostViewModel m, Widget? child) => _Editor(m);

  @override
  void onViewModelReady(StoryPostViewModel viewModel) => viewModel.pick();

  @override
  StoryPostViewModel viewModelBuilder(BuildContext context) => StoryPostViewModel(start);
}

enum _Tool { none, draw, text, emoji }

class _Editor extends StatefulWidget {
  const _Editor(this.m);
  final StoryPostViewModel m;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  /// the whole picture (photo + what is on it) and only what is on it (for a video)
  final _whole = GlobalKey(), _onTop = GlobalKey();
  _Tool _tool = _Tool.none;
  OcStoryLayer? _editing;   // the text being typed (new or changed)
  bool _moving = false, _overBin = false;
  Color _pen = ocStoryColors[2];
  OcStoryLayer? _held;   // the one under the finger
  late final _caption = TextEditingController(text: m.text);   // (kept: the bar it is in comes and goes)
  final _undone = <OcStroke>[];   // lines fading away
  int _drawn = 0;   // (repaints the lines while drawing)
  VideoPlayerController? _video;
  bool _rolls = false;

  StoryPostViewModel get m => widget.m;

  @override
  void initState() {
    super.initState();
    m.addListener(_modelChanged);
  }

  void _modelChanged() {
    final f = m.videoFile;
    if (f != null && _video == null) {
      final v = _video = VideoPlayerController.file(f);
      v.initialize().then((_) {
        if (!mounted) return;
        v
          ..setLooping(true)
          ..play();
        setState(() {});
      }).ignore();
      // (its first picture stays until the video really moves: no black in between)
      v.addListener(() {
        if (mounted && !_rolls && v.value.position > Duration.zero) setState(() => _rolls = true);
      });
    }
  }

  @override
  void dispose() {
    m.removeListener(_modelChanged);
    _video?.dispose();
    _caption.dispose();
    super.dispose();
  }

  // ---- painting what goes out --------------------------------------------------------------------------------

  Future<OcUpload?> _paint() async {
    final video = m.look != null;
    final box = (video ? _onTop : _whole).currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary) return null;
    await WidgetsBinding.instance.endOfFrame;   // (sending: everything on it stands in its last place now)
    // as wide as the picture (at most 1080), so nothing gets blurry or too heavy
    final img = m.image;
    final wanted = video ? m.look!.width : (img != null ? OcPhotoCanvas.pixelsOf(img, m.crop).width.round() : m.photo!.width);
    final ratio = (wanted.clamp(480, 1080) / box.size.width).clamp(1.0, 6.0);
    final image = await box.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) return null;
    return OcUpload(bytes: data.buffer.asUint8List(), filename: video ? 'overlay.png' : 'story.png', contentType: 'image/png');
  }

  // ---- tools -------------------------------------------------------------------------------------------------

  void _startText([OcStoryLayer? l]) => setState(() {
        _editing = l ?? OcStoryLayer.text(text: '', color: Colors.white);
        _tool = _Tool.text;
      });

  void _textDone() {
    final l = _editing;
    if (l != null) {
      final empty = l.text.trim().isEmpty;
      final isNew = !m.layers.contains(l);
      if (empty && !isNew) {
        m.removeLayer(l);
      } else if (!empty && isNew) {
        m.addLayer(l);
      } else {
        m.changed();
      }
    }
    setState(() {
      _editing = null;
      _tool = _Tool.none;
    });
  }

  void _addEmoji(String e) {
    m.addLayer(OcStoryLayer.emoji(e));
    setState(() => _tool = _Tool.none);
  }

  bool _onBin(Offset global) {
    final s = MediaQuery.sizeOf(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return (global - Offset(s.width / 2, s.height - bottom - 64)).distance < 56;
  }

  // ---- settings (who sees it, how long, answers) --------------------------------------------------------------

  Future<void> _settings() => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          insetPadding: const EdgeInsets.all(OcSpace.l),
          backgroundColor: Colors.transparent,
          child: ListenableBuilder(
            listenable: m,
            builder: (_, _) => _Settings(m, onAudience: () => _chooseAudience(dialogContext)),
          ),
        ),
      );

  Future<void> _chooseAudience(BuildContext at) async {
    final id = await showOcMenu(
      at,
      title: m.t('stories.whoSees'),
      closeLabel: m.t('stories.close'),
      actions: [
        for (final a in const [ApiStoryItemAudience.contacts, ApiStoryItemAudience.except, ApiStoryItemAudience.selected, ApiStoryItemAudience.everyone])
          OcMenuAction(id: a.wire, label: m.audienceLabel(a), icon: a == m.audience ? Icons.check_rounded : null),
      ],
    );
    if (id != null) await m.setAudience(ApiStoryItemAudience.fromJson(id));
  }

  // ---- the screen --------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final busy = m.photo == null && m.look == null && !m.isText;   // (the picker is open)
    return OcPageNotes(child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: _tool == _Tool.none,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _tool == _Tool.text ? _textDone() : setState(() => _tool = _Tool.none);
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: m.isText,
          body: busy
              ? SizedBox.expand(child: OcSwap(resize: false, expand: true, from: Offset.zero, child: m.opening ? _opening() : null))
              : Stack(children: [
                  Positioned.fill(child: IgnorePointer(ignoring: m.sending, child: m.isText ? _textStory() : _picture())),
                  // each comes and goes from its own side
                  _layer(top: true, key: 'top', _tool == _Tool.none && !_moving ? _topBar() : _tool == _Tool.draw ? _drawBar() : null),
                  _layer(bottom: true, key: 'bottom', _tool == _Tool.none && !_moving ? _bottomBar() : null),
                  _layer(bottom: true, key: 'bin', _moving ? _bin() : null),
                  _layer(top: true, bottom: true, key: 'text', _tool == _Tool.text && _editing != null ? _TextEntry(m: m, layer: _editing!, onDone: _textDone) : null),
                  _layer(top: true, bottom: true, key: 'emoji', _tool == _Tool.emoji ? _EmojiPicker(m: m, onPick: _addEmoji, onClose: () => setState(() => _tool = _Tool.none)) : null),
                ]),
        ),
      ),
    ));
  }

  /// something over the picture: a bar at the [top] or the [bottom], or (both) all over it. It slides in from its side
  /// (all over: it fades in) and leaves the same way; nothing there lets the fingers through to the picture.
  Widget _layer(Widget? child, {required String key, bool top = false, bool bottom = false}) {
    final all = top && bottom;
    return Positioned(
      key: ValueKey(key),
      left: 0,
      right: 0,
      top: top ? 0 : null,
      bottom: bottom ? 0 : null,
      child: OcSwap(
        resize: false,
        expand: all,
        from: all ? Offset.zero : Offset(0, top ? -.35 : .35),
        child: child,
      ),
    );
  }

  /// a video was picked: its first picture comes in a moment
  Widget _opening() => Center(
        key: const ValueKey('opening'),
        child: Semantics(
          button: true,
          label: m.t('up.stop'),
          child: GestureDetector(
            key: const Key('story-stop'),
            onTap: m.leave,
            child: const OcRing(part: null, size: 72, back: Colors.white12, child: Icon(Icons.close_rounded, color: Colors.white, size: 30)),
          ),
        ),
      );

  /// a text story: the colour, the text typed in the middle in its font
  Widget _textStory() {
    final g = OcGradient.parse(m.gradient);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: g, color: g == null ? context.oc.action : null),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(OcSpace.xl, 72, OcSpace.xl, 96),
            child: TextField(
              key: const Key('story-text'),
              autofocus: true,
              onChanged: m.typed,
              maxLines: null,
              textAlign: TextAlign.center,
              maxLength: StoryPostViewModel.maxText,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              cursorColor: Colors.white,
              style: OcType.story(m.font, m.text.length > 140 ? 24 : 34).copyWith(color: Colors.white),
              decoration: InputDecoration(
                border: InputBorder.none,
                counterText: '',
                hintText: m.t('stories.typeHint'),
                hintStyle: OcType.story(m.font, 34).copyWith(color: Colors.white.withValues(alpha: .6)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// the photo / video in its shape, what is on it over it
  Widget _picture() => OcCropZoom(crop: m.crop, still: m.sending, builder: (_, crop) => _pictureOf(crop));

  Widget _pictureOf(OcCrop crop) {
    final photo = m.photo;
    final video = m.look;
    final v = _video;
    final double aspect;
    if (video != null) {
      aspect = v != null && v.value.isInitialized ? v.value.aspectRatio : (video.height == 0 ? 9 / 16 : video.width / video.height);
    } else {
      final w = photo!.width == 0 ? 3 : photo.width, h = photo.height == 0 ? 4 : photo.height;
      final img = m.image;
      aspect = img != null ? OcPhotoCanvas.aspectOf(img, crop) : w / h;
    }
    final Widget base = video != null
        ? Stack(fit: StackFit.expand, children: [
            if (video.thumb.isNotEmpty) Image.memory(video.thumb, key: const Key('story-frame'), fit: BoxFit.cover, gaplessPlayback: true),
            if (v != null && v.value.isInitialized) AnimatedOpacity(opacity: _rolls ? 1 : 0, duration: context.motion(OcMotion.swap), child: VideoPlayer(v)),
          ])
        : m.image != null
            // cropped and turned (the crop screen)
            ? OcCroppedPhoto(image: m.image!, crop: crop)
            : Image.memory(Uint8List.fromList(photo!.upload.bytes), fit: BoxFit.cover, gaplessPlayback: true);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 56, bottom: 88),
        child: Center(
          child: AspectRatio(
            aspectRatio: aspect,
            // (straight edges, side to side: a photo is never shown with corners cut when it has the screen)
            child: ClipRect(
              child: RepaintBoundary(
                key: _whole,
                child: LayoutBuilder(builder: (_, c) {
                  final area = c.biggest;
                  return Stack(fit: StackFit.expand, children: [
                    base,
                    RepaintBoundary(
                      key: _onTop,
                      child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                        CustomPaint(painter: OcStrokesPainter(m.strokes, version: _drawn)),
                        if (!m.sending)
                          for (final s in _undone)
                            TweenAnimationBuilder<double>(
                              key: ObjectKey(s),
                              tween: Tween(begin: 1, end: 0),
                              duration: context.motion(OcMotion.swap),
                              onEnd: () => setState(() => _undone.remove(s)),
                              builder: (_, o, line) => Opacity(opacity: o, child: line),
                              child: CustomPaint(painter: OcStrokesPainter([s])),
                            ),
                        for (final l in m.layers)
                          if (l != _editing)
                            OcStoryLayerView(
                              key: ObjectKey(l),
                              layer: l,
                              area: area,
                              enabled: _tool == _Tool.none,
                              overBin: _overBin && l == _held,
                              still: m.sending,
                              onTap: l.emoji ? null : () => _startText(l),
                              onMoving: (at) {
                                if (at != null && !_moving) m.raise(l);
                                setState(() {
                                  _moving = at != null;
                                  if (at != null) _held = l;
                                  _overBin = at != null && _onBin(at);
                                });
                              },
                              onDropped: (at) {
                                if (_onBin(at)) {
                                  HapticFeedback.mediumImpact();
                                  m.removeLayer(l);
                                }
                                setState(() => _overBin = false);
                              },
                            ),
                        if (_tool == _Tool.draw)
                          GestureDetector(
                            key: const Key('story-draw-area'),
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (d) => setState(() {
                              m.strokes.add(OcStroke(_pen, .012)..points.add(Offset(d.localPosition.dx / area.width, d.localPosition.dy / area.height)));
                              _drawn++;
                            }),
                            onPanUpdate: (d) => setState(() {
                              m.strokes.last.points.add(Offset((d.localPosition.dx / area.width).clamp(0, 1), (d.localPosition.dy / area.height).clamp(0, 1)));
                              _drawn++;
                            }),
                            onPanEnd: (_) => m.changed(),
                          ),
                      ]),
                    ),
                  ]);
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _round(String tip, IconData icon, VoidCallback onTap, {Key? key, Widget? child}) => Semantics(
        button: true,
        label: tip,
        child: Tooltip(
          message: tip,
          child: OcPressable(
            key: key,
            onTap: onTap,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .38), shape: BoxShape.circle),
              child: child ?? Icon(icon, color: Colors.white, size: 22),
            ),
          ),
        ),
      );

  Widget _topBar() => KeyedSubtree(
        key: const ValueKey('tools'),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, 0),
            child: Row(children: [
              _round(m.t('stories.close'), Icons.close_rounded, () => Navigator.of(context).maybePop()),
              const Spacer(),
              // (on its way: nothing more is put on it)
              if (m.sending) const SizedBox(height: 44) else if (m.isText) ...[
                _round(m.t('stories.font'), Icons.text_fields_rounded, m.nextFont,
                    key: const Key('story-font'), child: Text('Aa', style: OcType.story(m.font, 17).copyWith(color: Colors.white))),
                const SizedBox(width: OcSpace.s),
                _round(m.t('stories.colour'), Icons.palette_outlined, m.nextColour, key: const Key('story-colour')),
              ] else ...[
                if (m.photo != null) ...[
                  _round(m.t('app.edit.crop'), Icons.crop_rotate_rounded, m.cropPhoto, key: const Key('story-crop')),
                  const SizedBox(width: OcSpace.s),
                ],
                _round(m.t('stories.stickers'), Icons.emoji_emotions_outlined, () => setState(() => _tool = _Tool.emoji), key: const Key('story-stickers')),
                const SizedBox(width: OcSpace.s),
                _round(m.t('stories.addText'), Icons.title_rounded, _startText, key: const Key('story-add-text')),
                const SizedBox(width: OcSpace.s),
                _round(m.t('stories.draw'), Icons.edit_outlined, () => setState(() => _tool = _Tool.draw), key: const Key('story-draw')),
              ],
            ]),
          ),
        ),
      );

  Widget _bottomBar() {
    final p = context.oc;
    return KeyedSubtree(
      key: const ValueKey('send'),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0x99000000)])),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.l, OcSpace.m, OcSpace.m),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const OcPageNoteSlot(night: true, padding: EdgeInsets.only(bottom: OcSpace.s)),
              if (!m.isText)
                Padding(
                  padding: const EdgeInsets.only(bottom: OcSpace.s),
                  child: TextField(
                    key: const Key('story-caption'),
                    controller: _caption,
                    readOnly: m.sending,
                    onChanged: m.typed,
                    maxLength: StoryPostViewModel.maxText,
                    minLines: 1,
                    maxLines: 3,
                    style: OcType.body.copyWith(color: Colors.white),
                    cursorColor: Colors.white,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: m.t('stories.captionHint'),
                      hintStyle: OcType.body.copyWith(color: Colors.white.withValues(alpha: .75)),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: .14),
                      contentPadding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              // after Share: how far it is, in words too
              OcSwap(
                child: !m.sending
                    ? null
                    : Padding(
                        key: const ValueKey('going'),
                        padding: const EdgeInsets.only(bottom: OcSpace.s),
                        child: ListenableBuilder(
                          listenable: m.moves,
                          builder: (_, _) => Text(
                            m.transferText(m.going ?? const OcTransfer(OcStep.preparing)),
                            key: const Key('story-going'),
                            textAlign: TextAlign.end,
                            style: OcType.meta.copyWith(color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                        ),
                      ),
              ),
              Row(children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OcPressable(
                      key: const Key('story-audience'),
                      onTap: m.sending ? null : _settings,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: OcSpace.m, vertical: 10),
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .4), borderRadius: BorderRadius.circular(22)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.group_outlined, color: Colors.white, size: 18),
                          const SizedBox(width: OcSpace.s),
                          Flexible(
                            child: Text(
                              '${m.audienceLine} · ${m.t('stories.hours', {'n': m.hours})}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OcType.body.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(Icons.expand_more_rounded, color: Colors.white, size: 20),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: OcSpace.m),
                Semantics(
                  button: true,
                  label: m.t('stories.share'),
                  child: OcPressable(
                    key: const Key('story-share'),
                    onTap: m.canShare
                        ? () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            m.share(paint: _paint);
                          }
                        : m.sending
                            ? () {}   // (in full colour: it says how far the story is)
                            : null,
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: m.canShare || m.sending ? p.action : p.action.withValues(alpha: .45), shape: BoxShape.circle),
                      child: OcSwap.grow(
                        resize: false,
                        child: m.sending
                            ? ListenableBuilder(key: const ValueKey('busy'), listenable: m.moves, builder: (_, _) => OcRing(part: m.going?.part, size: 44, color: p.onAction, back: Colors.transparent))
                            : Icon(Icons.send_rounded, key: const ValueKey('send'), color: p.onAction),
                      ),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  /// while something is dragged: drop it here and it goes
  Widget _bin() {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      key: const ValueKey('bin'),
      padding: EdgeInsets.only(bottom: bottom + 36),
      child: IgnorePointer(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedScale(
            scale: _overBin ? 1.25 : 1,
            duration: context.motion(OcMotion.swap),
            child: AnimatedContainer(
              duration: context.motion(OcMotion.swap),
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: _overBin ? const Color(0xFFE5484D) : Colors.black.withValues(alpha: .5), shape: BoxShape.circle, border: Border.all(color: Colors.white54)),
              child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
            ),
          ),
          const SizedBox(height: OcSpace.xs),
          Text(m.t('stories.dropToRemove'), style: OcType.meta.copyWith(color: Colors.white)),
        ]),
      ),
    );
  }

  /// drawing: the colours, undo, done
  Widget _drawBar() => KeyedSubtree(
        key: const ValueKey('pens'),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, 0),
            child: Row(children: [
              _round(m.t('stories.undo'), Icons.undo_rounded, m.strokes.isEmpty
                  ? () {}
                  : () => setState(() {
                        if (!context.reduceMotion) _undone.add(m.strokes.last);
                        m.undoStroke();
                      }), key: const Key('story-undo')),
              const SizedBox(width: OcSpace.s),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final c in ocStoryColors)
                      Semantics(
                        button: true,
                        selected: c == _pen,
                        child: GestureDetector(
                          onTap: () => setState(() => _pen = c),
                          child: OcColorDot(color: c, on: c == _pen, size: 30, ring: Colors.white, margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 7)),
                        ),
                      ),
                  ]),
                ),
              ),
              const SizedBox(width: OcSpace.s),
              TextButton(
                key: const Key('story-draw-done'),
                onPressed: () => setState(() => _tool = _Tool.none),
                child: Text(m.t('stories.done'), style: OcType.button.copyWith(color: Colors.white)),
              ),
            ]),
          ),
        ),
      );
}

/// Typing a text to put on the picture: the rest darkens, the text in the middle in its colour and font; on top the
/// font and the coloured box, under it the colours.
class _TextEntry extends StatefulWidget {
  const _TextEntry({required this.m, required this.layer, required this.onDone});
  final StoryPostViewModel m;
  final OcStoryLayer layer;
  final VoidCallback onDone;

  @override
  State<_TextEntry> createState() => _TextEntryState();
}

class _TextEntryState extends State<_TextEntry> {
  late final _c = TextEditingController(text: widget.layer.text);

  OcStoryLayer get l => widget.layer;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final style = OcType.story(l.font, 32);
    return SizedBox.expand(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: .6),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, 0),
              child: Row(children: [
                IconButton(
                  key: const Key('story-text-font'),
                  tooltip: m.t('stories.font'),
                  onPressed: () => setState(() => l.font = OcType.storyFonts[(OcType.storyFonts.indexOf(l.font) + 1) % OcType.storyFonts.length]),
                  icon: Text('Aa', style: OcType.story(l.font, 20).copyWith(color: Colors.white)),
                ),
                IconButton(
                  key: const Key('story-text-box'),
                  tooltip: m.t('stories.highlight'),
                  isSelected: l.boxed,
                  onPressed: () => setState(() => l.boxed = !l.boxed),
                  icon: Icon(l.boxed ? Icons.format_color_fill_rounded : Icons.format_color_text_rounded, color: Colors.white),
                ),
                const Spacer(),
                TextButton(
                  key: const Key('story-text-done'),
                  onPressed: () {
                    l.text = _c.text;
                    widget.onDone();
                  },
                  child: Text(m.t('stories.done'), style: OcType.button.copyWith(color: Colors.white)),
                ),
              ]),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: OcSpace.xl),
                  child: IntrinsicWidth(
                    child: AnimatedContainer(
                      duration: context.motion(OcMotion.swap),
                      constraints: const BoxConstraints(minWidth: 40),
                      padding: l.boxed ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6) : EdgeInsets.zero,
                      decoration: BoxDecoration(color: l.color.withValues(alpha: l.boxed ? 1 : 0), borderRadius: BorderRadius.circular(10)),
                      child: TextField(
                        key: const Key('story-layer-text'),
                        controller: _c,
                        autofocus: true,
                        maxLines: null,
                        maxLength: 200,
                        textAlign: TextAlign.center,
                        cursorColor: l.boxed ? ocReadableOn(l.color) : l.color,
                        onChanged: (v) => l.text = v,
                        style: style.copyWith(color: l.boxed ? ocReadableOn(l.color) : l.color),
                        decoration: const InputDecoration(border: InputBorder.none, counterText: '', isCollapsed: true),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: OcSpace.m),
                children: [
                  for (final c in ocStoryColors)
                    Semantics(
                      button: true,
                      selected: c == l.color,
                      child: GestureDetector(
                        onTap: () => setState(() => l.color = c),
                        child: OcColorDot(color: c, on: c == l.color, size: 32, ring: Colors.white, margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 12)),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The emoji to stick on it, full screen (no sheet).
class _EmojiPicker extends StatelessWidget {
  const _EmojiPicker({required this.m, required this.onPick, required this.onClose});
  final StoryPostViewModel m;
  final ValueChanged<String> onPick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: .82),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.xs, 0),
              child: Row(children: [
                Expanded(child: Text(m.t('stories.stickers'), style: OcType.heading.copyWith(color: Colors.white))),
                IconButton(tooltip: m.t('stories.close'), onPressed: onClose, icon: const Icon(Icons.close_rounded, color: Colors.white)),
              ]),
            ),
            // (the same tray as in the chat, in its night colours over the dark picture)
            Expanded(
              child: Theme(
                data: OcTheme.nightOf(context),
                child: Material(type: MaterialType.transparency, child: EmojiTray(onPick: onPick)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The story's settings, in a dialog: who sees it, how long it stays, answers.
class _Settings extends StatelessWidget {
  const _Settings(this.m, {required this.onAudience});
  final StoryPostViewModel m;
  final VoidCallback onAudience;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: 24,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.l, OcSpace.xs, OcSpace.xs),
          child: Row(children: [
            Expanded(child: Text(m.t('stories.settings'), style: OcType.heading.copyWith(color: p.ink))),
            IconButton(tooltip: m.t('stories.close'), onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: p.ink)),
          ]),
        ),
        OcListRow(
          key: const Key('story-audience-row'),
          leading: Icon(Icons.group_outlined, color: p.action),
          title: m.t('stories.whoSees'),
          subtitle: m.audienceLine,
          trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
          onTap: onAudience,
        ),
        Divider(height: 1, indent: 56, color: p.line),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: OcSpace.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.schedule_rounded, color: p.action),
              const SizedBox(width: OcSpace.m),
              Expanded(child: Text(m.t('stories.lasts'), style: OcType.body.copyWith(color: p.ink))),
            ]),
            const SizedBox(height: OcSpace.s),
            Row(children: [
              for (final h in StoryPostViewModel.hoursChoices) ...[
                if (h != StoryPostViewModel.hoursChoices.first) const SizedBox(width: OcSpace.s),
                Expanded(child: Center(child: OcChip(label: m.t('stories.hours', {'n': h}), selected: m.hours == h, onTap: () => m.setHours(h)))),
              ],
            ]),
          ]),
        ),
        Divider(height: 1, indent: 56, color: p.line),
        OcListRow(
          leading: Icon(Icons.reply_rounded, color: p.action),
          title: m.t('stories.allowReplies'),
          trailing: OcSwitch(value: m.replies, onChanged: m.setReplies, label: m.t('stories.allowReplies')),
          onTap: () => m.setReplies(!m.replies),
        ),
        const SizedBox(height: OcSpace.s),
      ]),
    );
  }
}
