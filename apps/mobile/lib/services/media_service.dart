import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:record/record.dart';
import 'package:video_compress/video_compress.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../models/video_cut.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api/oc_watch.dart';
import 'app_lock_service.dart';
import 'oc_pictures.dart';
import 'oc_videos.dart';
import 'picture_service.dart';
import 'api_service.dart';
import 'storage_service.dart';
import '../constants/oc_storage_keys.dart';

/// A photo picked or taken, ready to send.
class OcPickedPhoto {
  const OcPickedPhoto({required this.upload, required this.width, required this.height});
  final OcUpload upload;
  final int width, height;
}

/// A video picked and squeezed, ready to send: its first frame, its size on the screen and its length.
class OcPickedVideo {
  const OcPickedVideo({required this.upload, required this.thumb, required this.width, required this.height, required this.seconds});
  final OcUpload upload;

  /// the first frame (JPEG, small)
  final OcUpload thumb;
  final int width, height;
  final double seconds;
}

/// A video as it was picked: what the chat shows of it while it is made smaller.
class OcVideoLook {
  const OcVideoLook({required this.thumb, required this.width, required this.height, required this.seconds});

  /// a frame of it (JPEG; empty: none)
  final Uint8List thumb;
  final int width, height;
  final double seconds;
}

/// A document picked, ready to send.
class OcPickedDoc {
  const OcPickedDoc({required this.upload, required this.name, required this.mime});
  final OcUpload upload;
  final String name, mime;
}

/// Why a file can't be sent: the text to show ([key], with [args]).
class OcMediaLimit implements Exception {
  const OcMediaLimit(this.key, [this.args = const {}]);
  final String key;
  final Map<String, Object> args;
}

/// A voice message recorded, ready to send.
class OcRecording {
  const OcRecording({required this.upload, required this.seconds, required this.peaks, this.path});
  final OcUpload upload;

  /// a recording kept for listening before it is sent: the file on the phone (null otherwise)
  final String? path;
  final double seconds;

  /// 0–100, at most 64 (the waveform)
  final List<int> peaks;
}

/// Photos, voice messages and saving to the phone (C5, C6, C9): one place for the camera, the photo library, the
/// recorder, the player and the gallery. Permissions are asked by the screens first (PermissionService).
class MediaService with ListenableServiceMixin {
  MediaService() {
    listenToReactiveValues([_playing, _recording, _loaded, _speed]);
  }

  late final _picker = ImagePicker();
  AppLockService get _lock => locator<AppLockService>();   // (a picker of ours doesn't lock the app)

  // ---- C6 photos ----
  /// from the library or the camera; null when cancelled. Big photos are scaled down to 2048 px.
  Future<OcPickedPhoto?> pickPhoto({required bool camera}) async {
    final f = await _lock.picking(() => _picker.pickImage(source: camera ? ImageSource.camera : ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 85));
    return f == null ? null : _photo(f);
  }

  Future<OcPickedPhoto> _photo(XFile f) async {
    final bytes = await f.readAsBytes();
    final size = await _sizeOf(bytes);
    final name = f.name.isEmpty ? 'photo.jpg' : f.name;
    return OcPickedPhoto(
      upload: OcUpload(bytes: bytes, filename: name, contentType: f.mimeType ?? _typeOf(name)),
      width: size.$1,
      height: size.$2,
    );
  }

  /// a photo shared from another app (already scaled down to 2048 px, as a JPEG: Shares.kt, Shares.swift)
  Future<OcPickedPhoto> photoFrom(String path, String name) => _photo(XFile(path, name: name, mimeType: 'image/jpeg'));

  /// several from the library (at most [limit]); empty when cancelled
  Future<List<OcPickedPhoto>> pickPhotos({int limit = 10}) async {
    final files = await _lock.picking(() => _picker.pickMultiImage(maxWidth: 2048, maxHeight: 2048, imageQuality: 85, limit: limit));
    return [for (final f in files.take(limit)) await _photo(f)];
  }

  /// a picked photo, read (to draw it, to edit it); null when the phone can't
  static Future<ui.Image?> imageOf(OcPickedPhoto p) async {
    try {
      final b = p.upload.bytes;
      final codec = await ui.instantiateImageCodec(b is Uint8List ? b : Uint8List.fromList(b));
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      return image;
    } catch (_) {
      return null;
    }
  }

  /// a picture from the editor's bytes (PNG): sent as a JPEG, several times smaller, when the phone can make one
  static Future<OcPickedPhoto> photoOf(Uint8List png, int width, int height) async {
    final jpeg = await OcPictures.jpeg(png);
    return OcPickedPhoto(
      upload: jpeg != null && jpeg.length < png.length
          ? OcUpload(bytes: jpeg, filename: 'photo.jpg', contentType: 'image/jpeg')
          : OcUpload(bytes: png, filename: 'photo.png', contentType: 'image/png'),
      width: width,
      height: height,
    );
  }

  // ---- videos and documents (the server's limits: video 64 MB and 120 s, document 50 MB) ----
  static const maxVideoSeconds = 120, maxVideoMb = 64, maxDocMb = 50;

  /// the types the server takes, by extension
  static const docTypes = {
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'odt': 'application/vnd.oasis.opendocument.text',
    'ods': 'application/vnd.oasis.opendocument.spreadsheet',
    'odp': 'application/vnd.oasis.opendocument.presentation',
    'txt': 'text/plain',
    'csv': 'text/csv',
    'rtf': 'application/rtf',
  };

  /// a video from the library, or recorded now: where it is; null when cancelled
  Future<String?> pickVideoFile({bool camera = false}) async {
    final f = await _lock.picking(() => _picker.pickVideo(source: camera ? ImageSource.camera : ImageSource.gallery, maxDuration: camera ? const Duration(seconds: maxVideoSeconds) : null));   // (a long one is cut before it goes)
    return f?.path;
  }

  /// The picker's own copy of a video isn't needed any more (a long one takes a lot of room). Only a copy: never a file of the
  /// person's.
  Future<void> forget(String path) async {
    // (the iPhone's picker puts it in tmp, Android's among what may be thrown away)
    for (final folder in [() async => Directory.systemTemp, getTemporaryDirectory]) {
      try {
        final copies = await (await folder()).resolveSymbolicLinks(), file = await File(path).resolveSymbolicLinks();
        if (!file.startsWith('$copies/')) continue;
        await File(file).delete();
        return;
      } catch (_) {
        // (gone already)
      }
    }
  }

  /// What the video at [path] looks like, before it is made smaller: said in a moment. [cut]: only that part of it.
  Future<OcVideoLook> lookOf(String path, {OcVideoCut? cut}) async {
    var seconds = 0.0;
    try {
      seconds = ((await VideoCompress.getMediaInfo(path)).duration ?? 0) / 1000;
    } catch (_) {
      // (it is measured again once it is smaller)
    }
    Uint8List? frame;
    try {
      frame = await VideoThumbnail.thumbnailData(video: path, imageFormat: ImageFormat.JPEG, timeMs: ((cut?.from ?? 0) * 1000).round(), maxWidth: 480, quality: 60);
    } catch (_) {
      // (shown without a picture)
    }
    // (the frame is upright; the video's own numbers may lie on their side)
    final size = frame == null ? (0, 0) : await _sizeOf(frame);
    return OcVideoLook(thumb: frame ?? Uint8List(0), width: size.$1, height: size.$2, seconds: cut?.seconds ?? seconds);
  }

  /// a picture of the video at [path] (JPEG); null: it can't be read
  Future<Uint8List?> frameOf(String path) async {
    try {
      return await VideoThumbnail.thumbnailData(video: path, imageFormat: ImageFormat.JPEG, maxWidth: 720, quality: 75);
    } catch (_) {
      return null;
    }
  }

  /// a small picture of the video at [path], [at] seconds in (JPEG); null: there is none
  Future<Uint8List?> stripFrame(String path, double at) async {
    try {
      return await VideoThumbnail.thumbnailData(video: path, imageFormat: ImageFormat.JPEG, timeMs: (at * 1000).round(), maxHeight: 132, quality: 55);
    } catch (_) {
      return null;
    }
  }

  /// the video at [path], or only the part [cut] of it, squeezed to fit. Throws [OcMediaLimit] when it can't be sent.
  /// [onPart] says how far it is (0–1); stopping [watch] stops it ([OcStopped]).
  Future<OcPickedVideo> videoFrom(String path, {OcVideoCut? cut, OcWatch? watch, void Function(double part)? onPart}) {
    final mine = _squeezing.then((_) => _videoFrom(path, cut, watch, onPart));
    _squeezing = mine.then((_) {}, onError: (Object _) {});
    return mine;
  }

  /// (the phone makes one smaller at a time)
  Future<void> _squeezing = Future.value();

  Future<OcPickedVideo> _videoFrom(String path, OcVideoCut? cut, OcWatch? watch, void Function(double part)? onPart) async {
    if (watch?.isStopped ?? false) throw const OcStopped();
    if (cut == null) return _squeezed(path, watch, onPart);
    final part = await OcVideos.cut(path, cut, watch: watch, onPart: onPart);
    try {
      if (watch?.isStopped ?? false) throw const OcStopped();
      // (never the whole one instead: what was cut off may be the reason why)
      if (part == null) throw const OcMediaLimit('app.videoCutFailed');
      return part.small ? await _ready(await VideoCompress.getMediaInfo(part.path)) : await _squeezed(part.path, watch, onPart);
    } finally {
      if (part != null) unawaited(File(part.path).delete().catchError((Object _) => File(part.path)));
    }
  }

  Future<OcPickedVideo> _squeezed(String path, OcWatch? watch, void Function(double part)? onPart) async {
    final follows = VideoCompress.compressProgress$.subscribe((p) => onPart?.call((p / 100).clamp(0.0, 1.0)));
    var going = true;
    unawaited(watch?.stopped.then((_) {
      if (going) unawaited(VideoCompress.cancelCompression());
    }));
    MediaInfo? info;
    try {
      info = await VideoCompress.compressVideo(path, quality: VideoQuality.MediumQuality, includeAudio: true);
      // (one stopped just as it ended: the iPhone gives the next one back as stopped, not made smaller)
      if (info?.isCancel == true && !(watch?.isStopped ?? false)) info = await VideoCompress.compressVideo(path, quality: VideoQuality.MediumQuality, includeAudio: true);
    } finally {
      going = false;
      follows.unsubscribe();
    }
    if (watch?.isStopped ?? false) throw const OcStopped();
    return _ready(info);
  }

  /// a video made smaller, read to be sent
  Future<OcPickedVideo> _ready(MediaInfo? info) async {
    final out = info?.file ?? (info?.path == null ? null : File(info!.path!));
    if (info == null || out == null || info.isCancel == true) throw const OcMediaLimit('app.pickFailed');
    final seconds = (info.duration ?? 0) / 1000;
    if (seconds > maxVideoSeconds + .5) throw const OcMediaLimit('app.videoTooLong', {'n': maxVideoSeconds});
    final bytes = await out.readAsBytes();
    if (bytes.length > maxVideoMb * 1024 * 1024) throw const OcMediaLimit('app.fileTooBig', {'n': maxVideoMb});
    final frame = await VideoThumbnail.thumbnailData(video: out.path, imageFormat: ImageFormat.JPEG, maxWidth: 240, quality: 55);
    unawaited(out.delete().catchError((Object _) => out));   // (read: nobody needs the file)
    return OcPickedVideo(
      upload: OcUpload(bytes: bytes, filename: 'video.mp4', contentType: 'video/mp4'),
      thumb: OcUpload(bytes: frame ?? const <int>[], filename: 'thumb.jpg', contentType: 'image/jpeg'),
      width: info.width ?? 0,
      height: info.height ?? 0,
      seconds: seconds,
    );
  }

  /// a document from the phone's files; null when cancelled. Throws [OcMediaLimit] when it can't be sent.
  Future<OcPickedDoc?> pickDocument() async {
    final r = await _lock.picking(() => FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: docTypes.keys.toList(), withData: true));
    final f = r?.files.firstOrNull;
    if (f == null) return null;
    if (f.bytes == null && f.path == null) throw const OcMediaLimit('app.pickFailed');
    return _doc(f.name, f.bytes?.length ?? f.size, () async => f.bytes ?? await File(f.path!).readAsBytes());
  }

  /// the document at [path], shared from another app. Throws [OcMediaLimit] when it can't be sent.
  Future<OcPickedDoc> docFrom(String path, String name) async => _doc(name, await File(path).length(), File(path).readAsBytes);

  Future<OcPickedDoc> _doc(String name, int size, Future<Uint8List> Function() read) async {
    final mime = docTypes[name.split('.').last.toLowerCase()];
    if (mime == null) throw const OcMediaLimit('app.docType');
    if (size > maxDocMb * 1024 * 1024) throw const OcMediaLimit('app.fileTooBig', {'n': maxDocMb});
    return OcPickedDoc(upload: OcUpload(bytes: await read(), filename: name, contentType: mime), name: name, mime: mime);
  }

  // ---- C8 stickers: the team's (config) and mine (the server keeps up to 60) ----
  Future<List<ApiMySticker>> myStickers() async => (await locator<ApiService>().api.stickers()).stickers;

  /// a picture of mine as a sticker (the server cuts it to 512×512)
  Future<ApiMySticker> addSticker(OcUpload file) async => (await locator<ApiService>().api.sticker(file: file)).sticker;

  Future<void> removeSticker(String id) => locator<ApiService>().api.stickerRemove(ApiStickerRemoveInput(id: id));

  String _typeOf(String name) => switch (name.split('.').last.toLowerCase()) {
    'png' => 'image/png',
    'heic' => 'image/heic',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };

  /// the picture's size from its header (PNG / JPEG); 1×1 when unknown (the server measures it again)
  Future<(int, int)> _sizeOf(List<int> b) async {
    if (b.length > 24 && b[0] == 0x89 && b[1] == 0x50) {
      return ((b[16] << 24) | (b[17] << 16) | (b[18] << 8) | b[19], (b[20] << 24) | (b[21] << 16) | (b[22] << 8) | b[23]);
    }
    for (var i = 2; i + 9 < b.length;) {
      if (b[i] != 0xFF) break;
      final marker = b[i + 1], len = (b[i + 2] << 8) | b[i + 3];
      if (marker >= 0xC0 && marker <= 0xC3) return ((b[i + 7] << 8) | b[i + 8], (b[i + 5] << 8) | b[i + 6]);
      i += 2 + len;
    }
    return (1, 1);
  }

  // ---- C5 voice messages: recording ----
  late final _recorder = AudioRecorder();
  final _recording = ReactiveValue<bool>(false);
  final _levels = <double>[];
  StreamSubscription<Amplitude>? _amp;
  DateTime? _startedAt;
  String? _path;

  bool get recording => _recording.value;

  /// seconds so far
  double get recordedSeconds => _startedAt == null ? 0 : DateTime.now().difference(_startedAt!).inMilliseconds / 1000;

  /// the last levels, 0–1 (for the live waveform)
  List<double> get levels => List.unmodifiable(_levels.length > 40 ? _levels.sublist(_levels.length - 40) : _levels);

  Future<void> startRecording() async {
    if (_recording.value) return;
    final dir = await getTemporaryDirectory();
    _path = '${dir.path}/voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
    _levels.clear();
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1), path: _path!);
    _startedAt = DateTime.now();
    _amp = _recorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) {
      // dBFS (-60…0) → 0…1
      _levels.add(((a.current + 60) / 60).clamp(0.0, 1.0));
      notifyListeners();
    });
    _recording.value = true;
  }

  /// stop and keep it (null when nothing usable: under half a second)
  Future<OcRecording?> stopRecording() async {
    if (!_recording.value) return null;
    final secs = recordedSeconds;
    await _amp?.cancel();
    final path = await _recorder.stop();
    _recording.value = false;
    _startedAt = null;
    if (path == null || secs < .5) return null;
    final bytes = await File(path).readAsBytes();
    unawaited(File(path).delete().catchError((Object _) => File(path)));
    return OcRecording(
      upload: OcUpload(bytes: bytes, filename: 'voice.m4a', contentType: 'audio/mp4'),
      seconds: secs,
      peaks: _peaks(64),
    );
  }

  /// stop, and keep the file to listen to it before sending (null when nothing usable: under half a second); the caller
  /// deletes [OcRecording.path] when it is sent or thrown away
  Future<OcRecording?> stopForReview() async {
    if (!_recording.value) return null;
    final secs = recordedSeconds;
    await _amp?.cancel();
    final path = await _recorder.stop();
    _recording.value = false;
    _startedAt = null;
    if (path == null || secs < .5) {
      if (path != null) unawaited(File(path).delete().catchError((Object _) => File(path)));
      return null;
    }
    final bytes = await File(path).readAsBytes();
    return OcRecording(upload: OcUpload(bytes: bytes, filename: 'voice.m4a', contentType: 'audio/mp4'), seconds: secs, peaks: _peaks(64), path: path);
  }

  /// throw it away
  Future<void> cancelRecording() async {
    if (!_recording.value) return;
    await _amp?.cancel();
    final path = await _recorder.stop();
    _recording.value = false;
    _startedAt = null;
    if (path != null) unawaited(File(path).delete().catchError((Object _) => File(path)));
  }

  /// the levels squeezed into [n] bars, 0–100
  List<int> _peaks(int n) {
    if (_levels.isEmpty) return const [];
    final out = <int>[];
    final step = _levels.length / n;
    for (var i = 0; i < n && i * step < _levels.length; i++) {
      final a = (i * step).floor(), b = ((i + 1) * step).ceil().clamp(a + 1, _levels.length);
      out.add((_levels.sublist(a, b).reduce((x, y) => x > y ? x : y) * 100).round());
    }
    return out;
  }

  // ---- C5 voice messages: playing (one at a time) ----
  late final _player = AudioPlayer();
  final _playing = ReactiveValue<String?>(null);

  /// the voice message the player holds (its url): playing, or paused where it stopped
  final _loaded = ReactiveValue<String?>(null);
  String? get current => _loaded.value;

  /// the voice message playing now (its url)
  String? get playing => _playing.value;
  Stream<Duration> get position => _player.positionStream;

  /// how fast voice messages play: normal, 1.5 or 2 times (kept for the next ones, also after a restart)
  static const speeds = [1.0, 1.5, 2.0];
  late final _speed = ReactiveValue<double>(double.tryParse(locator<StorageService>().read(OcStorageKeys.voiceSpeed) ?? '') ?? 1);
  double get speed => speeds.contains(_speed.value) ? _speed.value : 1;

  /// the next speed, at once for the one playing
  Future<void> nextSpeed() async {
    _speed.value = speeds[(speeds.indexOf(speed) + 1) % speeds.length];
    await applySpeed();
    await locator<StorageService>().write(OcStorageKeys.voiceSpeed, '$speed');
  }

  /// tell the player (tests have none)
  Future<void> applySpeed() => _player.setSpeed(speed);

  /// play it, or pause it when it is the one playing; a paused one goes on from where it stopped
  Future<void> toggle(String url) async {
    if (_playing.value == url) {
      await _player.pause();
      _playing.value = null;
      return;
    }
    await _start(url);
  }

  /// go to [to] in that voice message and play from there (it starts if it was not playing)
  Future<void> seek(String url, Duration to) async {
    if (_loaded.value == url) {
      await _player.seek(to);
      if (_playing.value != url) await _start(url);
      return;
    }
    await _start(url, from: to);
  }

  Future<void> _start(String url, {Duration? from}) async {
    _playing.value = url;
    try {
      if (_loaded.value != url) {
        // (one of our server's is fetched first: the player itself can't say who I am, and it is refused)
        if (locator<ApiService>().fileHeaders(url).isEmpty) {
          await _player.setUrl(url);
        } else {
          final here = await locator<PictureService>().file(url);
          if (_playing.value != url) return;   // (paused, or another one, meanwhile)
          await _player.setFilePath(here.path);
        }
        _loaded.value = url;
      }
      await applySpeed();
      if (from != null) await _player.seek(from);
      unawaited(
        _player.play().whenComplete(() {
          // (play() also ends on a pause: only the end of the message resets it)
          if (_playing.value == url && _player.processingState == ProcessingState.completed) {
            _playing.value = null;
            _loaded.value = null;
          }
        }),
      );
    } catch (_) {
      _playing.value = null;
      _loaded.value = null;
      rethrow;
    }
  }

  Future<void> stopPlaying() async {
    await _player.stop();
    _playing.value = null;
    _loaded.value = null;
  }

  // ---- C9 save to the phone ----
  /// download a photo and put it in the phone's gallery
  Future<void> savePhoto(String url) async {
    final Uint8List bytes;
    if (url.startsWith('file:')) {
      bytes = await File.fromUri(Uri.parse(url)).readAsBytes();
    } else {
      bytes = await locator<ApiService>().download(url);
    }
    await Gal.putImageBytes(bytes, name: 'talkbie-${DateTime.now().millisecondsSinceEpoch}');
  }

  /// put a video (a file on the phone) in the phone's gallery
  Future<void> saveVideo(String path) => Gal.putVideo(path);
}
