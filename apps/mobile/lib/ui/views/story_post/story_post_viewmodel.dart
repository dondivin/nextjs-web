import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show Listenable, ValueNotifier;
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../models/photo_edit.dart' show OcCrop;
import '../../../services/api/generated/api_client.g.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api/oc_watch.dart';
import '../../../services/media_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/story_service.dart';
import '../../../services/toast_service.dart';
import '../../../services/transfer_service.dart';
import '../../../utils/gradient.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/oc_toast.dart';
import 'story_layers.dart';

/// How a new story starts: typed text, a photo or a video from the library, or the camera.
enum OcStoryStart { text, photo, video, camera }

/// The story editor (WhatsApp / Telegram-like). Text: typed big on a colour, with its font. Photo / video: emoji
/// stickers, texts and drawings put on it (dragged, pinched, turned, thrown away on the bin), the photo turned a
/// quarter at a time, and a caption. Who sees it, for how long and whether people can answer are in its settings.
/// A photo is sent with all that painted in; a video with it as a transparent picture shown over it.
class StoryPostViewModel extends BaseViewModel with OcTexts {
  StoryPostViewModel(this.start);

  final OcStoryStart start;
  final _stories = locator<StoryService>();
  final _media = locator<MediaService>();
  final _nav = locator<NavigationService>();
  final _toast = locator<ToastService>();

  static const maxText = 700;
  static const maxVideoSeconds = 60;
  static const maxVideoMb = 50;
  static const hoursChoices = [6, 12, 24, 48];

  OcPickedPhoto? photo;
  OcPickedVideo? video;

  /// a picked video before it is made smaller: its first picture and its shape
  OcVideoLook? look;

  /// it is picked, and its first picture is on its way
  bool opening = false;
  String text = '';
  int colour = 0;

  /// text stories: its font (one of [OcType.storyFonts])
  String font = OcType.storyFonts.first;

  /// photo / video: what is put on it, the lines drawn, and the photo's crop (a part of it, and quarter turns)
  final layers = <OcStoryLayer>[];
  final strokes = <OcStroke>[];
  OcCrop crop = const OcCrop();

  /// the photo decoded (to draw it cropped, and for the crop screen)
  ui.Image? image;

  /// the picked video, played in the editor
  File? videoFile;

  /// a photo or video with something put on it (or cropped / turned): it needs painting before it goes
  bool get edited => layers.isNotEmpty || strokes.isNotEmpty || !crop.isNone;

  ApiStoryItemAudience audience = ApiStoryItemAudience.contacts;
  List<String> people = const [];
  int hours = 24;
  bool replies = true;
  bool sending = false;

  bool get isText => start == OcStoryStart.text;
  String get gradient => OcGradient.roomColors[colour % OcGradient.roomColors.length];

  /// photo / video: pick it first (cancelled: back)
  Future<void> pick() async {
    if (isText) return;
    try {
      if (start == OcStoryStart.camera) {
        if (!await locator<PermissionFlow>().ensure(OcPermission.camera)) {
          _nav.back();
          return;
        }
        photo = await _media.pickPhoto(camera: true);
      } else if (start == OcStoryStart.photo) {
        photo = await _media.pickPhoto(camera: false);
      } else {
        final path = await _media.pickVideoFile();
        if (path != null) {
          opening = true;
          rebuildUi();
          // (too long for a story is said now, not after the wait)
          look = await _media.lookOf(path, most: maxVideoSeconds, tooLong: const OcMediaLimit('stories.err.videoLong', {'s': maxVideoSeconds}));
          if (_gone) return;
          videoFile = File(path);
          _ready = _prepare(path);
        }
      }
    } on OcStopped {
      return;   // (left while the video was made smaller)
    } on OcMediaLimit catch (e) {
      _toast.show(t(e.key, e.args), kind: OcToastKind.bad);
    } catch (_) {
      _toast.show(t('app.photoFailed'), kind: OcToastKind.bad);
    }
    if (_gone) return;
    if (photo == null && look == null) {
      _nav.back();
      return;
    }
    rebuildUi();
    if (photo != null) await _decode();
  }

  /// The video is made smaller while things are put on it: nobody waits for that, unless Share comes first. How far it is
  /// (0–1); null once it is done.
  final preparing = ValueNotifier<double?>(null);

  /// it is there, or it can't be sent (null, and this page is left)
  Future<OcPickedVideo?>? _ready;

  /// (left meanwhile: it stops)
  final _squeeze = OcWatch();
  bool _gone = false;
  void leave() {
    _squeeze.stop();
    _nav.back();
  }

  /// the story after Share: the video made smaller, then on its way to the server
  late final Listenable moves = Listenable.merge([preparing, _posting]);
  final _posting = locator<TransferService>().of(StoryService.postingKey);
  OcTransfer? get going => preparing.value == null ? _posting.value : OcTransfer(OcStep.preparing, done: (preparing.value! * 100).round(), total: 100);

  Future<OcPickedVideo?> _prepare(String path) async {
    preparing.value = 0;
    try {
      final v = await _media.videoFrom(path, watch: _squeeze, onPart: (p) {
        if (!_gone) preparing.value = p;
      });
      if (v.seconds > maxVideoSeconds + .5) throw const OcMediaLimit('stories.err.videoLong', {'s': maxVideoSeconds});
      if (v.upload.bytes.length > maxVideoMb * 1024 * 1024) throw const OcMediaLimit('stories.err.videoBig');
      return video = v;
    } on OcStopped {
      return null;
    } on OcMediaLimit catch (e) {
      _refuse(t(e.key, e.args));
    } catch (_) {
      _refuse(t('app.photoFailed'));
    } finally {
      if (!_gone) preparing.value = null;
    }
    return null;
  }

  void _refuse(String why) {
    if (_gone && !sending) return;   // (left without sharing: nothing to say)
    _toast.show(why, kind: OcToastKind.bad);
    if (_gone) return;
    // (a sheet may be open over the editor: it goes too)
    _nav.popUntil((r) => r.settings.name == Routes.storyPostView || r.isFirst);
    _nav.back();
  }

  void typed(String v) {
    text = v;
    rebuildUi();
  }

  void nextColour() {
    colour++;
    rebuildUi();
  }

  void nextFont() {
    font = OcType.storyFonts[(OcType.storyFonts.indexOf(font) + 1) % OcType.storyFonts.length];
    rebuildUi();
  }

  /// Crop the photo (the chat editor's crop screen: free, square, 4:5, 16:9, turn left / right).
  Future<void> cropPhoto() async {
    final img = image ?? await _decode();
    if (img == null) return;
    final r = await _nav.navigateToPhotoCropView(image: img, crop: crop);
    if (r is OcCrop) {
      crop = r;
      rebuildUi();
    }
  }

  Future<ui.Image?> _decode() async {
    final p = photo;
    if (p == null || p.upload.bytes.isEmpty) return null;
    try {
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(p.upload.bytes));
      image?.dispose();
      image = (await codec.getNextFrame()).image;
      rebuildUi();
      return image;
    } catch (_) {
      return null;   // (not a picture Flutter can read: shown as it is, no crop)
    }
  }

  void addLayer(OcStoryLayer l) {
    layers.add(l);
    rebuildUi();
  }

  void removeLayer(OcStoryLayer l) {
    layers.remove(l);
    rebuildUi();
  }

  /// a layer touched comes on top
  void raise(OcStoryLayer l) {
    if (layers.isNotEmpty && layers.last == l) return;
    layers
      ..remove(l)
      ..add(l);
    rebuildUi();
  }

  void changed() => rebuildUi();

  /// the last line drawn goes
  void undoStroke() {
    if (strokes.isNotEmpty) strokes.removeLast();
    rebuildUi();
  }

  void setHours(int h) {
    hours = h;
    rebuildUi();
  }

  void setReplies(bool v) {
    replies = v;
    rebuildUi();
  }

  String audienceLabel(ApiStoryItemAudience a) => t('stories.audience.${a.wire}');

  /// the line under "Who can see it"
  String get audienceLine => (audience == ApiStoryItemAudience.except || audience == ApiStoryItemAudience.selected) && people.isNotEmpty
      ? '${audienceLabel(audience)} · ${t('stories.peopleN', {'n': people.length})}'
      : audienceLabel(audience);

  /// a new audience; "except" and "only" ask for the people
  Future<void> setAudience(ApiStoryItemAudience a) async {
    if (a == ApiStoryItemAudience.except || a == ApiStoryItemAudience.selected) {
      final r = await _nav.navigateToStoryPeopleView(title: audienceLabel(a), selected: a == audience ? people : const []);
      if (r is! List<String>) return;
      if (a == ApiStoryItemAudience.selected && r.isEmpty) return;
      people = r;
    } else {
      people = const [];
    }
    audience = a;
    rebuildUi();
  }

  bool get canShare => !sending && (isText ? text.trim().isNotEmpty && text.length <= maxText : (photo != null || look != null || video != null));

  /// [paint]: the editor paints what was put on it (photo: all of it; video: only what is on it, see-through); it is
  /// asked only when something was put on it
  Future<void> share({Future<OcUpload?> Function()? paint}) async {
    if (!canShare) return;
    sending = true;
    rebuildUi();
    try {
      // (what is on it first: then the page may be left, and the story still goes)
      final painted = !isText && edited && paint != null ? await paint() : null;
      final v = video ?? await _ready;
      if (look != null && v == null) return;   // (it can't be sent: said already)
      final draft = isText
          ? OcStoryDraft.text(text: text.trim(), gradient: gradient, font: font)
          : v != null
              ? OcStoryDraft.video(file: v.upload, thumb: v.thumb, seconds: v.seconds, text: text.trim(), overlay: painted)
              : OcStoryDraft.photo(file: painted ?? photo!.upload, text: text.trim());
      await _stories.post(draft, OcStoryOptions(audience: audience, people: people, hours: hours, replies: replies));
      _toast.show(t('stories.posted'), kind: OcToastKind.ok);
      if (!_gone) _nav.back();
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      sending = false;
      if (!_gone) rebuildUi();
    }
  }

  @override
  void dispose() {
    _gone = true;
    if (!sending) _squeeze.stop();   // (shared: it goes on)
    preparing.dispose();
    image?.dispose();
    super.dispose();
  }
}
