import 'dart:async';
import 'dart:ui' show Rect, Size;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show Listenable, ValueNotifier;
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../models/photo_edit.dart';
import '../../../models/video_cut.dart';
import '../../../services/api/generated/api_client.g.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api/oc_watch.dart';
import '../../../services/media_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/story_service.dart';
import '../../../services/page_note_service.dart';
import '../../../services/transfer_service.dart';
import '../../../utils/gradient.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/oc_edit_picture.dart';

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
  final _notes = locator<PageNoteService>();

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
  final board = OcEditBoard();

  /// the photo decoded (to draw it cropped, and for the crop screen)
  ui.Image? image;

  /// the photo was read, whether it could be drawn or not
  bool ready = false;

  /// where the picked video is: played in the editor
  String? videoPath;

  /// a photo or video with something put on it (or cropped / turned): it needs painting before it goes
  bool get edited => board.edited;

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
          final seen = await _media.lookOf(path);
          if (_gone) return;
          look = seen;
          videoPath = path;
          // (a long one: its first minute, until something else is chosen)
          cutTo(OcVideoCut.first(seen.seconds, maxVideoSeconds), after: seen.seconds > maxVideoSeconds ? _settle : Duration.zero);
        }
      }
    } on OcStopped {
      return;   // (left while the video was made smaller)
    } on OcMediaLimit catch (e) {
      _notes.say(t(e.key, e.args), leaving: true);
    } catch (_) {
      _notes.say(t('app.photoFailed'), leaving: true);
    }
    if (_gone) return;
    if (photo == null && look == null) {
      _nav.back();
      return;
    }
    if (photo case final p?) {
      image = await MediaService.imageOf(p);   // (null: not a picture Flutter can read; shown as it is, no crop)
      if (_gone) return;
      ready = true;
      final img = image;
      board.size = img != null ? Size(img.width.toDouble(), img.height.toDouble()) : Size(p.width.toDouble(), p.height.toDouble());
    } else if (look case final v?) {
      board.size = v.width > 0 && v.height > 0 ? Size(v.width.toDouble(), v.height.toDouble()) : const Size(9, 16);
    }
    rebuildUi();
  }

  /// What is kept of the video. It is made smaller while things are put on it: nobody waits for that, unless Share comes first.
  /// Another part chosen: what was being made stops, and that part is made once it stays the same for a moment.
  OcVideoCut? cut;
  static const _settle = Duration(milliseconds: 1500);
  Timer? _later;
  void cutTo(OcVideoCut to, {Duration after = _settle}) {
    cut = to;
    _squeeze.stop();
    _squeeze = OcWatch();
    _ready = video = null;
    preparing.value = null;
    _later?.cancel();
    if (after == Duration.zero) {
      _made();
    } else {
      _later = Timer(after, _made);
    }
  }

  Future<OcPickedVideo?> _made() {
    _later?.cancel();
    return _ready ??= _prepare(videoPath!, cut, _squeeze);
  }

  /// How far that is (0–1); null once it is done.
  final preparing = ValueNotifier<double?>(null);

  /// it is there, or it can't be sent (null, and this page is left)
  Future<OcPickedVideo?>? _ready;

  /// (left meanwhile: it stops)
  var _squeeze = OcWatch();
  bool _gone = false;
  void leave() {
    _later?.cancel();
    _squeeze.stop();
    _nav.back();
  }

  /// the story after Share: the video made smaller, then on its way to the server
  late final Listenable moves = Listenable.merge([preparing, _posting]);
  final _posting = locator<TransferService>().of(StoryService.postingKey);
  OcTransfer? get going => preparing.value == null ? _posting.value : OcTransfer(OcStep.preparing, done: (preparing.value! * 100).round(), total: 100);

  Future<OcPickedVideo?> _prepare(String path, OcVideoCut? part, OcWatch mine) async {
    preparing.value = 0;
    final all = part == null || part.to <= 0 || part.keepsAll(look?.seconds ?? 0);
    try {
      final v = await _media.videoFrom(path, cut: all ? null : part, watch: mine, onPart: (p) {
        if (!_gone && mine == _squeeze) preparing.value = p;
      });
      if (mine != _squeeze) return null;   // (another part was chosen meanwhile)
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
      if (!_gone && mine == _squeeze) preparing.value = null;
    }
    return null;
  }

  void _refuse(String why) {
    if (_gone && !sending) return;   // (left without sharing: nothing to say)
    _notes.say(why, leaving: !_gone);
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

  /// Crop the photo (the chat editor's crop screen: free, square, 4:5, 16:9, turn left / right). [room]: where it is on the
  /// editor's page.
  Future<void> cropPhoto(Rect room) async {
    final img = image;
    if (img == null) return board.setAway(false);
    final r = await _nav.navigateToPhotoCropView(image: img, crop: board.crop, board: board, room: room);
    if (r is OcCrop) board.setCrop(r);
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
      final v = video ?? (look == null ? null : await _made());
      if (look != null && v == null) return;   // (it can't be sent: said already)
      final draft = isText
          ? OcStoryDraft.text(text: text.trim(), gradient: gradient, font: font)
          : v != null
              ? OcStoryDraft.video(file: v.upload, thumb: v.thumb, seconds: v.seconds, text: text.trim(), overlay: painted)
              : OcStoryDraft.photo(file: painted ?? photo!.upload, text: text.trim());
      await _stories.post(draft, OcStoryOptions(audience: audience, people: people, hours: hours, replies: replies));
      if (!_gone) _nav.back();
    } on OcError catch (e) {
      _notes.say(e.message ?? t('auth.err.generic'));
    } finally {
      sending = false;
      if (_gone) _forget();
      if (!_gone) {
        board.release();
        rebuildUi();
      }
    }
  }

  void _forget() {
    if (videoPath case final p?) unawaited(_media.forget(p));
  }

  @override
  void dispose() {
    _gone = true;
    _later?.cancel();
    if (!sending) {
      _squeeze.stop();
      _forget();
    }   // (shared: it goes on)
    preparing.dispose();
    image?.dispose();
    board.dispose();
    super.dispose();
  }
}
