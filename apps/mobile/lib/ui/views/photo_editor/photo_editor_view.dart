import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/media_service.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'photo_editor_viewmodel.dart';

/// C7 Photo editor: [OcMediaEditor] (crop, stickers, text, pen) with the caption, "view once" and Send under the photo.
/// Gives back the edited photo and caption (Navigator result).
class PhotoEditorView extends StackedView<PhotoEditorViewModel> {
  const PhotoEditorView({super.key, required this.photo, this.image, this.caption = '', this.canOnce = false, this.to = ''});

  final OcPickedPhoto photo;

  /// [photo], read already: the page comes in with it
  final ui.Image? image;
  final String caption;

  /// the chat is end-to-end encrypted: the photo can be sent to be opened once
  final bool canOnce;

  /// the chat it goes to
  final String to;

  @override
  Widget builder(BuildContext context, PhotoEditorViewModel m, Widget? child) {
    final img = m.image;
    return OcPageNotes(
      child: OcMediaEditor(
        board: m.board,
        base: img != null
            ? RawImage(image: img, fit: BoxFit.fill, filterQuality: FilterQuality.medium)
            : Image.memory(Uint8List.fromList(photo.upload.bytes), fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined, color: Colors.white38, size: 64)),
        busy: m.isBusy || img == null,
        onClose: m.close,
        onCrop: m.openCrop,
        stickers: m.stickers,
        onStickers: m.loadStickers,
        onMakeSticker: m.makeSticker,
        under: to.isEmpty ? 84 : 84 + OcType.lineOf(context, OcType.meta) + OcSpace.s,
        bottom: _bottom(context, m),
      ),
    );
  }

  Widget _bottom(BuildContext context, PhotoEditorViewModel m) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, OcSpace.m),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const OcPageNoteSlot(night: true),
        OcSwap(
          child: m.once
              ? Padding(
                  key: const ValueKey('once'),
                  padding: const EdgeInsets.only(bottom: OcSpace.s),
                  child: Text(m.t('once.toggleOn'), key: const Key('once-on'), textAlign: TextAlign.center, style: OcType.meta.copyWith(color: Colors.white)),
                )
              : null,
        ),
        if (to.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: OcSpace.s),
            child: Text(m.t('app.sendTo', {'name': to}), key: const Key('editor-to'), maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: Colors.white)),
          ),
        OcCaptionBar(
          controller: m.caption,
          hint: m.t('app.edit.caption'),
          sendLabel: m.t('chat.sendAria'),
          busy: m.isBusy,
          onSend: m.send,
          end: !canOnce
              ? null
              : Semantics(
                button: true,
                toggled: m.once,
                label: m.t('once.toggle'),
                excludeSemantics: true,
                child: GestureDetector(
                  key: const Key('editor-once'),
                  behavior: HitTestBehavior.opaque,
                  onTap: m.toggleOnce,
                  child: SizedBox(width: 48, height: 52, child: Center(child: OcSwap.grow(resize: false, child: Icon(m.once ? Icons.looks_one_rounded : Icons.looks_one_outlined, key: ValueKey(m.once), size: 28, color: Colors.white)))),
                ),
              ),
        ),
      ]),
    );
  }

  @override
  PhotoEditorViewModel viewModelBuilder(BuildContext context) => PhotoEditorViewModel(photo: photo, image: image, caption: caption);

  @override
  void onViewModelReady(PhotoEditorViewModel viewModel) => viewModel.load();
}
