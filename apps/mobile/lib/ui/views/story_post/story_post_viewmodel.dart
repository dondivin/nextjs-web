import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../models/photo_edit.dart' show OcCrop;
import '../../../services/api/generated/api_client.g.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/media_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/story_service.dart';
import '../../../services/toast_service.dart';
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

  /// the picked video written to a file, to play it in the editor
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
        final v = await _media.pickVideo();
        if (v != null && v.seconds > maxVideoSeconds + .5) throw const OcMediaLimit('stories.err.videoLong', {'s': maxVideoSeconds});
        if (v != null && v.upload.bytes.length > maxVideoMb * 1024 * 1024) throw const OcMediaLimit('stories.err.videoBig');
        video = v;
        if (v != null) {
          final f = File('${(await getTemporaryDirectory()).path}/story-edit-${DateTime.now().microsecondsSinceEpoch}.mp4');
          await f.writeAsBytes(v.upload.bytes, flush: true);
          videoFile = f;
        }
      }
    } on OcMediaLimit catch (e) {
      _toast.show(t(e.key, e.args), kind: OcToastKind.bad);
    } catch (_) {
      _toast.show(t('app.photoFailed'), kind: OcToastKind.bad);
    }
    if (photo == null && video == null) {
      _nav.back();
      return;
    }
    rebuildUi();
    if (photo != null) await _decode();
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

  bool get canShare => !sending && (isText ? text.trim().isNotEmpty && text.length <= maxText : (photo != null || video != null));

  /// [paint]: the editor paints what was put on it (photo: all of it; video: only what is on it, see-through); it is
  /// asked only when something was put on it
  Future<void> share({Future<OcUpload?> Function()? paint}) async {
    if (!canShare) return;
    sending = true;
    rebuildUi();
    try {
      final painted = !isText && edited && paint != null ? await paint() : null;
      final draft = isText
          ? OcStoryDraft.text(text: text.trim(), gradient: gradient, font: font)
          : video != null
              ? OcStoryDraft.video(file: video!.upload, thumb: video!.thumb, seconds: video!.seconds, text: text.trim(), overlay: painted)
              : OcStoryDraft.photo(file: painted ?? photo!.upload, text: text.trim());
      await _stories.post(draft, OcStoryOptions(audience: audience, people: people, hours: hours, replies: replies));
      _toast.show(t('stories.posted'), kind: OcToastKind.ok);
      _nav.back();
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      sending = false;
      rebuildUi();
    }
  }

  @override
  void dispose() {
    image?.dispose();
    final f = videoFile;
    if (f != null) f.delete().ignore();
    super.dispose();
  }
}
