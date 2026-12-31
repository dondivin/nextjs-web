import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../models/photo_edit.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/config_service.dart';
import '../../../services/media_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_edit_picture.dart';
import '../../widgets/common/oc_media_editor.dart';
import '../../widgets/common/oc_message_menu.dart';

/// What the editor gives back: the photo to send, its caption, and whether it can be opened one time only.
typedef OcEditedPhoto = ({OcPickedPhoto photo, String caption, bool once});

/// C7 Photo editor (and C8 stickers on it): crop, text, stickers, drawing, a caption, Send. Untouched photos go as
/// they are; edited ones are drawn again at full size ([OcEditBoard.take]).
class PhotoEditorViewModel extends BaseViewModel with OcTexts {
  PhotoEditorViewModel({required this.photo, this.image, String caption = ''}) {
    this.caption.text = caption;
    if (image != null) _sized();
  }

  final OcPickedPhoto photo;
  final caption = TextEditingController();
  final board = OcEditBoard();

  /// the photo, read (before this page opens, so it comes in with its photo)
  ui.Image? image;

  /// "View once" is on
  bool once = false;
  void toggleOnce() {
    once = !once;
    rebuildUi();
  }

  Future<void> load() async {
    if (image != null) return;
    image = await MediaService.imageOf(photo);
    if (image != null) _sized();
    rebuildUi();
  }

  void _sized() => board.size = Size(image!.width.toDouble(), image!.height.toDouble());

  // ---- crop ----
  Future<void> openCrop(Rect room) async {
    final img = image;
    if (img == null) return board.setAway(false);
    final r = await locator<NavigationService>().navigateToPhotoCropView(image: img, crop: board.crop, board: board, room: room);
    if (r is OcCrop) board.setCrop(r);
  }

  // ---- C8 stickers: mine (+ to make one from a photo; hold to remove), then the team's ----
  List<ApiMySticker> mine = const [];
  bool _stickersLoaded = false;

  String stickerUrl(String url) => locator<ApiService>().fileUrl(url);

  List<OcEditSticker> get stickers => [
        for (final s in mine) (url: stickerUrl(s.url), label: t('app.edit.mySticker'), onHold: () => stickerMenu(s)),
        for (final s in locator<ConfigService>().config?.stickers ?? const <ApiTeamSticker>[]) (url: stickerUrl(s.url), label: s.name, onHold: null),
      ];

  Future<void> loadStickers() async {
    if (_stickersLoaded) return;
    _stickersLoaded = true;
    try {
      mine = await locator<MediaService>().myStickers();
      rebuildUi();
    } on OcError {
      _stickersLoaded = false;   // (offline: the team's stickers only)
    }
  }

  Future<void> makeSticker() async {
    final p = await locator<MediaService>().pickPhoto(camera: false);
    if (p == null) return;
    try {
      final s = await locator<MediaService>().addSticker(p.upload);
      mine = [s, ...mine];
      rebuildUi();
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
    }
  }

  Future<void> stickerMenu(ApiMySticker s) async {
    final pick = await locator<MenuService>().show(
      closeLabel: t('md.close'),
      actions: [OcMenuAction(id: 'remove', label: t('app.edit.removeSticker'), icon: Icons.delete_outline_rounded, danger: true)],
    );
    if (pick != 'remove') return;
    try {
      await locator<MediaService>().removeSticker(s.id);
      mine = mine.where((x) => x.id != s.id).toList();
      rebuildUi();
    } on OcError catch (e) {
      locator<PageNoteService>().say(e.message ?? t('auth.err.generic'));
    }
  }

  // ---- send ----
  Future<void> send() async {
    if (isBusy) return;
    var out = photo;
    if (board.edited && image != null) {
      setBusy(true);
      final done = await board.take(width: board.crop.kept(board.size).width);
      if (done != null) out = await MediaService.photoOf(Uint8List.fromList(done.png), done.width, done.height);
      if (done == null) {
        board.release();
        return setBusy(false);
      }
    }
    locator<NavigationService>().back(result: (photo: out, caption: caption.text.trim(), once: once));
  }

  void close() => locator<NavigationService>().back();

  @override
  void dispose() {
    caption.dispose();
    board.dispose();
    image?.dispose();
    super.dispose();
  }
}
