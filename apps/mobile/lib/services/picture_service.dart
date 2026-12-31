import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/digests/sha256.dart';

import '../app/app.locator.dart';
import 'api/http_transport.dart';
import 'api_service.dart';
import 'logger_service.dart';

/// Pictures of people and groups, kept on the phone: downloaded once, then read from here, so they are there when the
/// app opens, also offline. A new picture has a new address, so a kept one is never out of date.
/// Voice messages that aren't end-to-end encrypted too, while they are listened to ([file]).
/// In the phone's temporary folder: counted and emptied with "clear cache" (DataService); then downloaded again.
class PictureService {
  final _log = locator<LoggerService>();

  /// tests replace it
  static Future<Directory> Function() folder = () async => Directory('${(await getTemporaryDirectory()).path}/oc-faces');

  /// tests replace it
  late Future<Uint8List> Function(String url) download = (url) => OcHttpTransport.download(url, client: _client ??= http.Client(), headers: locator<ApiService>().fileHeaders(url));
  http.Client? _client;

  /// the most they may take on the phone; over it the oldest go
  static int most = 60 * 1024 * 1024;

  Future<File> _file(String url) async {
    final name = SHA256Digest().process(utf8.encode(url)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    // (a player tells a sound by its ending)
    final end = RegExp(r'\.(m4a|mp4|aac|mp3|ogg|webm|wav)$').firstMatch(Uri.tryParse(url)?.path ?? '')?[0] ?? '';
    return File('${(await folder()).path}/$name$end');
  }

  /// the picture at [url]: from the phone, else downloaded and kept
  Future<Uint8List> bytes(String url) async {
    final f = await _file(url);
    try {
      final kept = await f.readAsBytes();
      if (kept.isNotEmpty) return kept;
    } on FileSystemException {
      // (not here yet)
    }
    final got = await download(url);
    try {
      await f.parent.create(recursive: true);
      // (written aside first: a half one is never read)
      final half = await File('${f.path}.${identityHashCode(got)}').writeAsBytes(got, flush: true);
      await half.rename(f.path);
    } on FileSystemException catch (e) {
      _log.warn('pictures: not kept', e);   // (the phone is full: it is shown all the same)
    }
    return got;
  }

  /// what is at [url] as a file of the phone (a player reads that, not bytes)
  Future<File> file(String url) async {
    final f = await _file(url);
    if (!await f.exists()) await bytes(url);
    return f;
  }

  /// a picture that can't be read: the next time it is downloaded again
  Future<void> forget(String url) async {
    try {
      await (await _file(url)).delete();
    } on FileSystemException {
      // (it wasn't kept)
    }
  }

  /// Have the pictures at [urls] ready to draw, so they show with the page and not after it; at most [within].
  Future<void> ready(Iterable<String> urls, {required Duration within}) async {
    final waiting = urls.toSet().toList().iterator;
    Future<void> some() async {
      while (waiting.moveNext()) {
        await _one(waiting.current);
      }
    }

    await Future.wait([for (var i = 0; i < 6; i++) some()]).timeout(within, onTimeout: () => const []);
  }

  Future<void> _one(String url) {
    final done = Completer<void>();
    final stream = OcKeptPicture(url).resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    void end() {
      if (done.isCompleted) return;
      done.complete();
      // (after this turn: Flutter keeps a picture only once its first frame was given out)
      scheduleMicrotask(() => stream.removeListener(l));
    }

    l = ImageStreamListener((image, _) {
      image.dispose();
      end();
    }, onError: (_, _) => end());   // (no network, or gone: the initials show)
    stream.addListener(l);
    return done.future;
  }

  /// the oldest go when there are too many
  Future<void> tidy() async {
    try {
      final dir = await folder();
      if (!await dir.exists()) return;
      final all = [
        await for (final f in dir.list())
          if (f is File) (f, await f.stat()),
      ]..sort((a, b) => b.$2.modified.compareTo(a.$2.modified));
      var size = 0;
      for (final (f, s) in all) {
        size += s.size;
        if (size > most) await f.delete();
      }
    } on FileSystemException catch (e) {
      _log.warn('pictures: not tidied', e);
    }
  }

  /// signed out: the pictures of this account's people go too
  Future<void> signedOut() async {
    try {
      final dir = await folder();
      if (await dir.exists()) await dir.delete(recursive: true);
    } on FileSystemException catch (e) {
      _log.warn('pictures: not removed', e);
    }
  }
}

/// A picture of a person or group by its address, through [PictureService]. One copy in memory serves every size.
@immutable
class OcKeptPicture extends ImageProvider<OcKeptPicture> {
  const OcKeptPicture(this.url, {this.side = 384});
  final String url;

  /// as many points across as the largest place needs (a face from the server has 512)
  final int side;

  @override
  Future<OcKeptPicture> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(OcKeptPicture key, ImageDecoderCallback decode) =>
      _KeptPictureStream(codec: _load(decode), scale: 1, debugLabel: url, informationCollector: () => [DiagnosticsProperty('Picture', url)]);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final store = locator<PictureService>();
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(await store.bytes(url));
      return await decode(buffer, getTargetSize: (w, h) => w <= side || h <= side ? ui.TargetImageSize(width: w, height: h) : w < h ? ui.TargetImageSize(width: side) : ui.TargetImageSize(height: side));
    } catch (_) {
      // (not remembered as failed: tried again the next time it is shown)
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      await store.forget(url);
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is OcKeptPicture && other.url == url && other.side == side;

  @override
  int get hashCode => Object.hash(url, side);
}

/// One that can't be had after it left the screen (a map moved on, no internet) is no error of the app: nobody waits for it.
class _KeptPictureStream extends MultiFrameImageStreamCompleter {
  _KeptPictureStream({required super.codec, required super.scale, super.debugLabel, super.informationCollector});

  @override
  void reportError({DiagnosticsNode? context, required Object exception, StackTrace? stack, InformationCollector? informationCollector, bool silent = false}) {
    if (hasListeners) super.reportError(context: context, exception: exception, stack: stack, informationCollector: informationCollector, silent: silent);
  }
}
