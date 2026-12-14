import 'dart:async';
import 'dart:io';

import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';

/// A photo picked or taken, ready to send.
class OcPickedPhoto {
  const OcPickedPhoto({required this.upload, required this.width, required this.height});
  final OcUpload upload;
  final int width, height;
}

/// A voice message recorded, ready to send.
class OcRecording {
  const OcRecording({required this.upload, required this.seconds, required this.peaks});
  final OcUpload upload;
  final double seconds;

  /// 0–100, at most 64 (the waveform)
  final List<int> peaks;
}

/// Photos, voice messages and saving to the phone (C5, C6, C9): one place for the camera, the photo library, the
/// recorder, the player and the gallery. Permissions are asked by the screens first (PermissionService).
class MediaService with ListenableServiceMixin {
  MediaService() {
    listenToReactiveValues([_playing, _recording]);
  }

  late final _picker = ImagePicker();

  // ---- C6 photos ----
  /// from the library or the camera; null when cancelled. Big photos are scaled down to 2048 px.
  Future<OcPickedPhoto?> pickPhoto({required bool camera}) async {
    final f = await _picker.pickImage(source: camera ? ImageSource.camera : ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 85);
    if (f == null) return null;
    final bytes = await f.readAsBytes();
    final size = await _sizeOf(bytes);
    final name = f.name.isEmpty ? 'photo.jpg' : f.name;
    return OcPickedPhoto(upload: OcUpload(bytes: bytes, filename: name, contentType: f.mimeType ?? _typeOf(name)), width: size.$1, height: size.$2);
  }

  /// several from the library (at most [limit]); empty when cancelled
  Future<List<OcPickedPhoto>> pickPhotos({int limit = 10}) async {
    final files = await _picker.pickMultiImage(maxWidth: 2048, maxHeight: 2048, imageQuality: 85, limit: limit);
    final out = <OcPickedPhoto>[];
    for (final f in files.take(limit)) {
      final bytes = await f.readAsBytes();
      final size = await _sizeOf(bytes);
      final name = f.name.isEmpty ? 'photo.jpg' : f.name;
      out.add(OcPickedPhoto(upload: OcUpload(bytes: bytes, filename: name, contentType: f.mimeType ?? _typeOf(name)), width: size.$1, height: size.$2));
    }
    return out;
  }

  /// a picture from bytes (the editor's output: PNG)
  static OcPickedPhoto photoOf(List<int> png, int width, int height) => OcPickedPhoto(upload: OcUpload(bytes: png, filename: 'photo.png', contentType: 'image/png'), width: width, height: height);

  // ---- C8 stickers: the team's (config) and mine (the server keeps up to 60) ----
  Future<List<ApiMySticker>> myStickers() async => (await locator<ApiService>().api.stickers()).stickers;

  /// a picture of mine as a sticker (the server cuts it to 512×512)
  Future<ApiMySticker> addSticker(OcUpload file) async => (await locator<ApiService>().api.sticker(file: file)).sticker;

  Future<void> removeSticker(String id) => locator<ApiService>().api.stickerRemove(ApiStickerRemoveInput(id: id));

  String _typeOf(String name) => switch (name.split('.').last.toLowerCase()) { 'png' => 'image/png', 'heic' => 'image/heic', 'webp' => 'image/webp', _ => 'image/jpeg' };

  /// the picture's size from its header (PNG / JPEG); 1×1 when unknown (the server measures it again)
  Future<(int, int)> _sizeOf(List<int> b) async {
    if (b.length > 24 && b[0] == 0x89 && b[1] == 0x50) return ((b[16] << 24) | (b[17] << 16) | (b[18] << 8) | b[19], (b[20] << 24) | (b[21] << 16) | (b[22] << 8) | b[23]);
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
    return OcRecording(upload: OcUpload(bytes: bytes, filename: 'voice.m4a', contentType: 'audio/mp4'), seconds: secs, peaks: _peaks(64));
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

  /// the voice message playing now (its url)
  String? get playing => _playing.value;
  Stream<Duration> get position => _player.positionStream;

  /// play it, or pause it when it is the one playing
  Future<void> toggle(String url) async {
    if (_playing.value == url) {
      await _player.pause();
      _playing.value = null;
      return;
    }
    _playing.value = url;
    try {
      await _player.setUrl(url);
      unawaited(_player.play().whenComplete(() {
        if (_playing.value == url && _player.processingState == ProcessingState.completed) _playing.value = null;
      }));
    } catch (_) {
      _playing.value = null;
      rethrow;
    }
  }

  Future<void> stopPlaying() async {
    await _player.stop();
    _playing.value = null;
  }

  // ---- C9 save to the phone ----
  /// download a photo and put it in the phone's gallery
  Future<void> savePhoto(String url) async {
    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) throw HttpException('download failed (${res.statusCode})');
    await Gal.putImageBytes(res.bodyBytes, name: 'oddsclub-${DateTime.now().millisecondsSinceEpoch}');
  }
}
