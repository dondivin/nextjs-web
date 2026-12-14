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

/// C7 Photo editor: ✕ · crop · text · stickers · draw over the photo; colours (draw, text) or the sticker tray under
/// it; then the caption and Send. Gives back the edited photo and caption (Navigator result).
class PhotoEditorView extends StackedView<PhotoEditorViewModel> {
  PhotoEditorView({super.key, required this.photo, this.caption = ''});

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
            child: Container(width: 44, height: 44, decoration: BoxDecoration(color: on ? Colors.white : Colors.white24, shape: BoxShape.circle), child: Icon(icon, color: on ? p.action : Colors.white, size: 22)),
          ),
        );
    final img = m.image;
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.m, OcSpace.s),
            child: Row(children: [
              IconButton(key: const Key('editor-close'), tooltip: m.t('md.close'), onPressed: m.close, icon: const Icon(Icons.close_rounded, color: Colors.white)),
              const Spacer(),
              if (m.tool == EditTool.draw && m.layers.isNotEmpty) tool(Icons.undo_rounded, m.t('app.edit.undo'), m.undo),
              tool(Icons.crop_rounded, m.t('app.edit.crop'), m.openCrop, key: const Key('editor-crop')),
              tool(Icons.title_rounded, m.t('app.edit.text'), m.addText, key: const Key('editor-text')),
              tool(Icons.emoji_emotions_outlined, m.t('app.edit.stickers'), () => m.setTool(EditTool.sticker), on: m.tool == EditTool.sticker, key: const Key('editor-stickers')),
              tool(Icons.edit_outlined, m.t('app.edit.draw'), () => m.setTool(EditTool.draw), on: m.tool == EditTool.draw, key: const Key('editor-draw')),
            ]),
          ),
          Expanded(
            child: Center(
              child: img == null
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
                      child: LayoutBuilder(builder: (context, box) {
                        return ClipRRect(
                          borderRadius: OcShapes.r(OcShapes.cardRadius),
                          child: RepaintBoundary(
                            key: _canvas,
                            child: LayoutBuilder(builder: (context, inner) {
                              Offset norm(Offset o, Size s) => Offset((o.dx / s.width).clamp(0, 1), (o.dy / s.height).clamp(0, 1));
                              final canvas = OcPhotoCanvas(
                                image: img,
                                crop: m.crop,
                                layers: m.layers,
                                selected: m.selected,
                                onSelect: m.select,
                                onMove: m.tool == EditTool.draw ? null : m.moved,
                                onRemove: m.remove,
                                removeLabel: m.t('app.edit.remove'),
                              );
                              if (m.tool != EditTool.draw) return GestureDetector(onTap: () => m.select(null), child: canvas);
                              return LayoutBuilder(builder: (context, _) {
                                return GestureDetector(
                                  key: const Key('editor-pad'),
                                  onPanStart: (d) {
                                    final s = (context.findRenderObject() as RenderBox).size;
                                    m.strokeStart(norm(d.localPosition, s));
                                  },
                                  onPanUpdate: (d) {
                                    final s = (context.findRenderObject() as RenderBox).size;
                                    m.strokeTo(norm(d.localPosition, s));
                                  },
                                  onPanEnd: (_) => m.strokeEnd(),
                                  child: canvas,
                                );
                              });
                            }),
                          ),
                        );
                      }),
                    ),
            ),
          ),
          if (m.tool == EditTool.sticker)
            _StickerTray(m)
          else if (m.tool == EditTool.draw || m.selected != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: OcSpace.m),
              child: OcColorDots(colors: PhotoEditorViewModel.colors, selected: m.color, onPick: m.pickColor, labelOf: m.colorLabel),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, OcSpace.m),
            child: Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: Colors.white12, borderRadius: OcShapes.r(23)),
                  child: TextField(
                    key: const Key('editor-caption'),
                    controller: m.caption,
                    style: OcType.message.copyWith(color: Colors.white),
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(border: InputBorder.none, hintText: m.t('app.edit.caption'), hintStyle: OcType.message.copyWith(color: Colors.white54)),
                  ),
                ),
              ),
              const SizedBox(width: OcSpace.s),
              OcPressable(
                key: const Key('editor-send'),
                onTap: img == null || m.isBusy
                    ? null
                    : () {
                        final s = (_canvas.currentContext?.findRenderObject() as RenderBox?)?.size ?? const Size(1, 1);
                        m.send(_capture, s);
                      },
                label: m.t('chat.sendAria'),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: p.action, shape: BoxShape.circle),
                  child: m.isBusy ? Padding(padding: const EdgeInsets.all(15), child: CircularProgressIndicator(strokeWidth: 2, color: p.onAction)) : Icon(Icons.arrow_upward_rounded, color: p.onAction),
                ),
              ),
            ]),
          ),
        ]),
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
  const _StickerTray(this.m);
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
