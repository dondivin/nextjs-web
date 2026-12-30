import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../models/photo_edit.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/config_service.dart';
import '../../../services/media_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../widgets/common/oc_toast.dart';

enum EditTool { move, draw, sticker }

/// What the editor gives back: the photo to send, its caption, and whether it can be opened one time only.
typedef OcEditedPhoto = ({OcPickedPhoto photo, String caption, bool once});

/// C7 Photo editor (and C8 stickers on it): crop, text, stickers, drawing, a caption, Send. Untouched photos go as
/// they are; edited ones are drawn again at full size (the view captures the canvas).
class PhotoEditorViewModel extends BaseViewModel with OcTexts {
  PhotoEditorViewModel({required this.photo, String caption = ''}) {
    this.caption.text = caption;
  }

  final OcPickedPhoto photo;
  final caption = TextEditingController();

  ui.Image? image;
  OcCrop crop = const OcCrop();
  final layers = <OcLayer>[];
  EditTool tool = EditTool.move;

  /// "View once" is on
  bool once = false;
  void toggleOnce() {
    once = !once;
    rebuildUi();
  }

  OcPlaced? selected;

  /// a finger is drawing or moving something: the bars get out of the way
  bool touching = false;
  void _touch(bool on) => touching = on;

  /// the picture is being saved: everything on it stands still
  bool still = false;

  static const colors = [Color(0xFFFFFFFF), Color(0xFFB8E2FF), Color(0xFF8A1538), Color(0xFFF2C14E), Color(0xFF1DB37A), Color(0xFF1B1B1B)];
  Color color = colors[1];

  Future<void> load() async {
    final codec = await ui.instantiateImageCodec(Uint8List.fromList(photo.upload.bytes));
    image = (await codec.getNextFrame()).image;
    rebuildUi();
  }

  bool get edited => layers.isNotEmpty || !crop.isNone;

  void setTool(EditTool t) {
    tool = tool == t ? EditTool.move : t;
    selected = null;
    _touch(false);
    if (tool == EditTool.sticker) loadStickers();
    rebuildUi();
  }

  void pickColor(Color c) {
    color = c;
    final s = selected;
    if (s is OcTextLayer) s.color = c;
    rebuildUi();
  }

  String colorLabel(Color c) => t('app.edit.color${colors.indexOf(c) + 1}');

  void select(OcPlaced? l) {
    selected = l;
    rebuildUi();
  }

  void moved() {
    _touch(true);
    rebuildUi();
  }

  void moveEnd() {
    _touch(false);
    rebuildUi();
  }

  void remove(OcLayer l) {
    layers.remove(l);
    if (identical(selected, l)) selected = null;
    _touch(false);
    rebuildUi();
  }

  /// the last thing added
  void undo() {
    if (layers.isEmpty) return;
    remove(layers.last);
  }

  // ---- crop ----
  Future<void> openCrop() async {
    final img = image;
    if (img == null) return;
    final r = await locator<NavigationService>().navigateToPhotoCropView(image: img, crop: crop);
    if (r is OcCrop) {
      crop = r;
      rebuildUi();
    }
  }

  // ---- text ----
  Future<void> addText() async {
    final r = await locator<DialogService>().showCustomDialog(variant: DialogType.name, title: t('app.edit.text'), description: '', mainButtonTitle: t('app.edit.add'), secondaryButtonTitle: t('search.cancel'));
    final text = r?.confirmed == true ? r!.data as String? : null;
    if (text == null || text.isEmpty) return;
    final l = OcTextLayer(text: text, color: color == colors.last ? colors.first : color);
    layers.add(l);
    selected = l;
    tool = EditTool.move;
    rebuildUi();
  }

  // ---- draw ----
  OcStroke? _stroke;
  void strokeStart(Offset p) {
    _stroke = OcStroke(color: color, width: .012)..points.add(p);
    layers.add(_stroke!);
    _touch(true);
    rebuildUi();
  }

  void strokeTo(Offset p) {
    _stroke?.points.add(p);
    rebuildUi();
  }

  void strokeEnd() {
    _stroke = null;
    _touch(false);
    rebuildUi();
  }

  // ---- C8 stickers: the team's, then mine (+ to make one from a photo; hold to remove) ----
  List<ApiTeamSticker> get teamStickers => locator<ConfigService>().config?.stickers ?? const [];
  List<ApiMySticker> mine = const [];
  bool _stickersLoaded = false;

  String stickerUrl(String url) => locator<ApiService>().fileUrl(url);

  Future<void> loadStickers() async {
    if (_stickersLoaded) return;
    _stickersLoaded = true;
    try {
      mine = await locator<MediaService>().myStickers();
      rebuildUi();
    } on OcError {
      // (guests / offline: the team's stickers only)
    }
  }

  void addSticker(String url) => _place(OcStickerLayer(url: stickerUrl(url)));
  void addEmoji(String emoji) => _place(OcEmojiLayer(emoji: emoji));

  void _place(OcPlaced l) {
    layers.add(l);
    selected = l;
    tool = EditTool.move;
    rebuildUi();
  }

  Future<void> makeSticker() async {
    final p = await locator<MediaService>().pickPhoto(camera: false);
    if (p == null) return;
    try {
      final s = await runBusyFuture(locator<MediaService>().addSticker(p.upload), throwException: true);
      mine = [s, ...mine];
      addSticker(s.url);
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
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
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  // ---- send ----
  /// the edited picture: [settle] waits until the canvas shows it finished and gives its size there; [capture] draws
  /// it at [pixelRatio] and gives PNG bytes
  Future<void> send(Future<Uint8List?> Function(double pixelRatio) capture, Future<Size> Function() settle) async {
    final img = image;
    if (img == null) return;
    var out = photo;
    if (edited) {
      selected = null;
      still = true;   // (no ✕, nothing half-way in or out)
      rebuildUi();
      final shown = await settle();
      final px = _pixels(img);
      final ratio = (px.width / shown.width).clamp(1.0, 2048 / (shown.width > shown.height ? shown.width : shown.height));
      final png = await runBusyFuture(capture(ratio));
      still = false;
      if (png == null) return rebuildUi();
      out = await MediaService.photoOf(png, (shown.width * ratio).round(), (shown.height * ratio).round());
    }
    locator<NavigationService>().back(result: (photo: out, caption: caption.text.trim(), once: once));
  }

  Size _pixels(ui.Image img) {
    final odd = crop.turns.isOdd;
    final tw = (odd ? img.height : img.width).toDouble(), th = (odd ? img.width : img.height).toDouble();
    return Size(crop.rect.width * tw, crop.rect.height * th);
  }

  void close() => locator<NavigationService>().back();

  @override
  void dispose() {
    caption.dispose();
    image?.dispose();
    super.dispose();
  }
}
