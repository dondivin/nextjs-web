import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:stacked/stacked.dart';

import '../../../services/media_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'photo_editor_viewmodel.dart';
import '../emoji_tray/emoji_tray.dart';

/// C7 Photo editor: ✕ · crop · text · stickers · draw over the photo; colours (draw, text) or the sticker tray under
/// it; then the caption and Send. Gives back the edited photo and caption (Navigator result).
/// It moves like WhatsApp's (the owner's exception to "no motion", for the photo editor): the bars arrive, tools and
/// trays slide in and out, things pop onto the photo, and the bars fade while a finger draws or drags.
class PhotoEditorView extends StackedView<PhotoEditorViewModel> {
  PhotoEditorView({super.key, required this.photo, this.caption = '', this.canOnce = false});

  /// the chat is end-to-end encrypted: the photo can be sent to be opened once
  final bool canOnce;

  final OcPickedPhoto photo;
  final String caption;
  final _canvas = GlobalKey();

  Future<Uint8List?> _capture(double ratio) async {
    final b = _canvas.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return null;
    final img = await b.toImage(pixelRatio: ratio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data?.buffer.asUint8List();
  }

  /// waits until the canvas is drawn in its last state, then says how big it is
  Future<Size> _settle() async {
    await WidgetsBinding.instance.endOfFrame;
    return (_canvas.currentContext?.findRenderObject() as RenderBox?)?.size ?? const Size(1, 1);
  }

  @override
  Widget builder(BuildContext context, PhotoEditorViewModel m, Widget? child) {
    final p = context.oc;
    Widget tool(IconData icon, String label, VoidCallback onTap, {bool on = false, Key? key}) => Padding(
          padding: const EdgeInsets.only(left: OcSpace.s),
          child: OcPressable(
            key: key,
            onTap: onTap,
            selected: on,
            label: label,
            child: AnimatedContainer(
              duration: context.motion(OcMotion.swap),
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: on ? Colors.white : Colors.white24, shape: BoxShape.circle),
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: on ? p.action : Colors.white),
                duration: context.motion(OcMotion.swap),
                builder: (_, c, _) => Icon(icon, color: c, size: 22),
              ),
            ),
          ),
        );
    // the bars get out of the way while a finger draws or drags
    Widget bar(Widget child) => IgnorePointer(
          ignoring: m.touching,
          child: AnimatedOpacity(opacity: m.touching ? 0 : 1, duration: context.motion(OcMotion.swap), child: child),
        );
    final img = m.image;
    final drawing = m.tool == EditTool.draw;
    return OcPageNotes(child: Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(children: [
          OcArrive(
            rise: -OcMotion.arriveRise,
            child: bar(Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.m, OcSpace.s),
              child: Row(children: [
                IconButton(key: const Key('editor-close'), tooltip: m.t('md.close'), onPressed: m.close, icon: const Icon(Icons.close_rounded, color: Colors.white)),
                const Spacer(),
                OcSwap.grow(child: drawing && m.layers.isNotEmpty ? tool(Icons.undo_rounded, m.t('app.edit.undo'), m.undo, key: const Key('editor-undo')) : null),
                tool(Icons.crop_rounded, m.t('app.edit.crop'), m.openCrop, key: const Key('editor-crop')),
                tool(Icons.title_rounded, m.t('app.edit.text'), m.addText, key: const Key('editor-text')),
                tool(Icons.emoji_emotions_outlined, m.t('app.edit.stickers'), () => m.setTool(EditTool.sticker), on: m.tool == EditTool.sticker, key: const Key('editor-stickers')),
                tool(Icons.edit_outlined, m.t('app.edit.draw'), () => m.setTool(EditTool.draw), on: drawing, key: const Key('editor-draw')),
              ]),
            )),
          ),
          Expanded(
            child: Center(
              // the photo grows into its place once it is read
              child: AnimatedSwitcher(
                duration: context.motion(OcMotion.fade),
                switchInCurve: OcMotion.curve,
                transitionBuilder: (child, t) => FadeTransition(opacity: t, child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(t), child: child)),
                child: img == null ? const CircularProgressIndicator(color: Colors.white) : _photo(m, img),
              ),
            ),
          ),
          const OcPageNoteSlot(night: true),
          bar(OcSwap(
            child: m.tool == EditTool.sticker
                ? _StickerTray(m)
                : drawing || m.selected != null
                    ? Padding(
                        key: const ValueKey('colours'),
                        padding: const EdgeInsets.symmetric(vertical: OcSpace.m),
                        child: OcColorDots(colors: PhotoEditorViewModel.colors, selected: m.color, onPick: m.pickColor, labelOf: m.colorLabel),
                      )
                    : null,
          )),
          bar(OcSwap(
            child: m.once
                ? Padding(
                    key: const ValueKey('once'),
                    padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, 0),
                    child: Text(m.t('once.toggleOn'), key: const Key('once-on'), textAlign: TextAlign.center, style: OcType.meta.copyWith(color: Colors.white)),
                  )
                : null,
          )),
          OcArrive(
            child: bar(
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, OcSpace.m),
                child: Row(children: [
                  Expanded(
                    child: Container(
                      padding: EdgeInsets.only(left: 16, right: canOnce ? 2 : 16),
                      decoration: BoxDecoration(color: Colors.white12, borderRadius: OcShapes.r(23)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Expanded(
                          child: TextField(
                            key: const Key('editor-caption'),
                            controller: m.caption,
                            style: OcType.message.copyWith(color: Colors.white),
                            maxLines: 3,
                            minLines: 1,
                            decoration: InputDecoration(border: InputBorder.none, hintText: m.t('app.edit.caption'), hintStyle: OcType.message.copyWith(color: Colors.white54)),
                          ),
                        ),
                        if (canOnce)
                          Semantics(
                            button: true,
                            toggled: m.once,
                            label: m.t('once.toggle'),
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: const Key('editor-once'),
                              behavior: HitTestBehavior.opaque,
                              onTap: m.toggleOnce,
                              child: SizedBox(width: 48, height: 48, child: Center(child: OcSwap.grow(resize: false, child: Icon(m.once ? Icons.looks_one_rounded : Icons.looks_one_outlined, key: ValueKey(m.once), size: 28, color: Colors.white)))),
                            ),
                          ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: OcSpace.s),
                  OcPressable(
                    key: const Key('editor-send'),
                    onTap: img == null || m.isBusy
                        ? null
                        : () => m.send(_capture, _settle),
                    label: m.t('chat.sendAria'),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
                      child: Center(
                          child: OcSwap.grow(
                            resize: false,
                            child: m.isBusy
                                ? SizedBox.square(key: const ValueKey('busy'), dimension: 22, child: CircularProgressIndicator(strokeWidth: 2, color: p.onAction))
                                : Icon(Icons.arrow_upward_rounded, key: const ValueKey('send'), color: p.onAction),
                          ),
                        ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    ));
  }

  /// the photo with what is on it: this is what gets saved. One tree for every tool, so nothing on it starts over.
  Widget _photo(PhotoEditorViewModel m, ui.Image img) {
    final drawing = m.tool == EditTool.draw;
    // (straight edges, side to side, as it will be seen)
    return ClipRect(
      child: RepaintBoundary(
        key: _canvas,
        child: LayoutBuilder(builder: (context, _) {
          Offset at(Offset o) {
            final s = (context.findRenderObject() as RenderBox).size;
            return Offset((o.dx / s.width).clamp(0, 1), (o.dy / s.height).clamp(0, 1));
          }

          return GestureDetector(
            key: const Key('editor-pad'),
            onTap: drawing ? null : () => m.select(null),
            onPanStart: drawing ? (d) => m.strokeStart(at(d.localPosition)) : null,
            onPanUpdate: drawing ? (d) => m.strokeTo(at(d.localPosition)) : null,
            onPanEnd: drawing ? (_) => m.strokeEnd() : null,
            onPanCancel: drawing ? m.strokeEnd : null,
            child: OcPhotoCanvas(
              image: img,
              crop: m.crop,
              layers: m.layers,
              selected: m.selected,
              still: m.still,
              onSelect: m.select,
              onMove: drawing ? null : m.moved,
              onMoveEnd: m.moveEnd,
              onRemove: m.remove,
              removeLabel: m.t('app.edit.remove'),
            ),
          );
        }),
      ),
    );
  }

  @override
  PhotoEditorViewModel viewModelBuilder(BuildContext context) => PhotoEditorViewModel(photo: photo, caption: caption);

  @override
  void onViewModelReady(PhotoEditorViewModel viewModel) => viewModel.load();
}

/// C8 the sticker tray: the team's stickers, then mine (+ makes one from a photo; hold one of mine to remove it).
class _StickerTray extends StatelessWidget {
  const _StickerTray(this.m) : super(key: const ValueKey('stickers'));
  final PhotoEditorViewModel m;

  @override
  Widget build(BuildContext context) {
    Widget tile(String url, String label, {VoidCallback? onLongPress}) => Padding(
          padding: const EdgeInsets.only(right: OcSpace.s),
          child: OcStickerTile(url: m.stickerUrl(url), label: label, onTap: () => m.addSticker(url), onLongPress: onLongPress, dark: true),
        );
    return SizedBox(
      key: const Key('sticker-tray'),
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: OcSpace.s),
        children: [
          OcPressable(
            key: const Key('sticker-emoji'),
            onTap: () async {
              final e = await showEmojiSheet(context, closeLabel: m.t('md.close'), night: true);
              if (e != null) m.addEmoji(e);
            },
            label: m.t('emoji.label'),
            child: Container(
              width: 72,
              height: 72,
              margin: const EdgeInsets.only(right: OcSpace.s),
              decoration: BoxDecoration(color: Colors.white12, borderRadius: OcShapes.r(16)),
              child: const Icon(Icons.emoji_emotions_outlined, color: Colors.white, size: 30),
            ),
          ),
          OcPressable(
            key: const Key('sticker-make'),
            onTap: m.isBusy ? null : m.makeSticker,
            label: m.t('app.edit.makeSticker'),
            child: Container(
              width: 72,
              height: 72,
              margin: const EdgeInsets.only(right: OcSpace.s),
              decoration: BoxDecoration(border: Border.all(color: Colors.white38), borderRadius: OcShapes.r(16)),
              child: m.isBusy ? const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.add_rounded, color: Colors.white),
            ),
          ),
          for (final s in m.mine) tile(s.url, m.t('app.edit.mySticker'), onLongPress: () => m.stickerMenu(s)),
          for (final s in m.teamStickers) tile(s.url, s.name),
        ],
      ),
    );
  }
}
