import 'dart:async';
import 'dart:io';

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../models/gif.dart';
import '../models/space.dart';
import 'api/generated/api_models.g.dart';
import 'api/oc_watch.dart';
import 'api_service.dart';
import 'data_service.dart';
import 'e2ee/oc_sealed.dart';
import 'e2ee_service.dart';
import 'expiry_service.dart';
import 'logger_service.dart';
import 'transfer_service.dart';

/// The files of messages (photos, videos, GIFs, voice messages, documents), on this phone, as WhatsApp does it: each is brought here
/// once, then always shown, played and opened from here, offline too. Nothing of a chat is ever shown straight from its web address. One that doesn't
/// come by itself (J11) has a button to download it.
/// Those of encrypted chats are E2eeService's (named by their digest); the others are kept under their message (ExpiryService.copyOf),
/// erased with it, and counted and freed by SpaceService.
class MessageFilesService with ListenableServiceMixin {
  MessageFilesService() {
    unawaited(ready);
    // (the network is back: what failed without it is tried again)
    locator<DataService>().backOnline.listen((_) {
      if (_failed.isEmpty) return;
      _failed.clear();
      notifyListeners();
    });
  }

  final _log = locator<LoggerService>(), _data = locator<DataService>(), _transfers = locator<TransferService>();
  E2eeService get _e2ee => locator<E2eeService>();

  /// as many at once come by themselves; the others wait their turn, the last one asked first (it is the one on the screen)
  static const atOnce = 3;

  Directory? _dir;

  /// (false only for a moment after the app starts: no button to download what may be here)
  bool get known => _dir != null;

  /// known where they are: until then none of them is said to be here
  late final Future<void> ready = () async {
    try {
      _dir = await ExpiryService.openDir();
      notifyListeners();
    } catch (e) {
      _log.warn('files: no folder', e);
    }
  }();

  // ---- what a message has ----
  /// null: no file (a view-once photo has its own way: nothing keeps it)
  static OcFileKind? kindOf(ApiMessage m) => m.once != null || m.locked != null || m.expired != null
      ? null
      : m.image != null || m.gif != null
      ? OcFileKind.photo
      : m.video != null
      ? OcFileKind.video
      : m.voice != null
      ? OcFileKind.voice
      : m.doc != null
      ? OcFileKind.doc
      : null;

  static String _url(ApiMessage m) => kindOf(m) == null ? '' : m.image?.url ?? OcGif.of(m)?.url ?? m.video?.url ?? m.voice?.url ?? m.doc?.url ?? '';

  static String _name(ApiMessage m) => m.image != null
      ? 'photo.jpg'
      : m.gif != null
      ? 'gif.webp'
      : m.video != null
      ? 'video.mp4'
      : m.voice != null
      // (a player tells a sound by its ending)
      ? 'voice${RegExp(r'\.(m4a|mp4|aac|mp3|ogg|webm|wav)$').firstMatch(Uri.tryParse(_url(m))?.path ?? '')?[0] ?? '.m4a'}'
      : m.doc!.name;

  /// it has a file to download (or here already)
  static bool has(ApiMessage m) => _url(m).isNotEmpty;

  /// its file here under its real name (null: the folder isn't known yet)
  File? _file(ApiMessage m) => _dir == null ? null : ExpiryService.fileIn(_dir!, m.id, _name(m));

  /// where it is on this phone (`file:`); null: not here
  String? at(ApiMessage m) {
    final u = _url(m);
    if (u.isEmpty) return null;
    if (_sealed(u)) {
      if (_e2ee.openedFile(u) case final here?) return here;
    }
    final f = _file(m);
    return f != null && f.existsSync() ? f.uri.toString() : null;
  }

  static bool _sealed(String u) => u.startsWith('sealed:') || u.startsWith('file:');

  /// it is removed from here (to free space): it waits for a tap
  bool _freed(ApiMessage m) => _e2ee.freed(_url(m)) || (_dir != null && ExpiryService.fileIn(_dir!, m.id, ExpiryService.freedMark, safe: false).existsSync());

  // ---- bringing it here ----
  final _jobs = <String, _Job>{};
  final _line = <_Job>[];
  int _busy = 0;

  /// asked for a moment ago (while a bubble was drawn), not started yet
  final _asked = <String>{};
  final _failed = <String>{}, _stopped = <String>{};

  /// it is on its way, or about to be: a ring, not a button
  bool coming(ApiMessage m) => _asked.contains(m.id) || _jobs.containsKey(m.id) || _keeping.containsKey(m.id);

  /// it couldn't be had: a tap tries again
  bool failed(ApiMessage m) => _failed.contains(m.id);

  /// It is on the screen (or just arrived): bring it if its kind comes by itself now. May be called while drawing.
  void want(ApiMessage m, {bool mine = false}) {
    final kind = kindOf(m);
    if (kind == null || _url(m).isEmpty || m.id.startsWith('local-') || coming(m) || _failed.contains(m.id) || _stopped.contains(m.id)) return;
    // (my own photo or GIF was just sent from here: nothing to ask)
    bool may() => (mine && kind == OcFileKind.photo) || _data.loads(kind);
    if (!may() || at(m) != null || _freed(m)) return;
    _asked.add(m.id);
    scheduleMicrotask(() async {
      await ready;
      await _keeping[m.id];
      _asked.remove(m.id);
      if (_dir == null || _jobs.containsKey(m.id)) return;
      if (at(m) != null || _freed(m)) return notifyListeners();   // (it was here: only now that is known)
      final job = _add(m, may);
      _line.add(job);
      _next();
    });
  }

  /// Bring it now, before the others (a tap): its address here, or null when it was stopped (or isn't sent yet). Throws when it can't be had.
  Future<String?> bring(ApiMessage m) async {
    await ready;
    await _keeping[m.id];
    if (at(m) case final here?) return here;
    if (_url(m).isEmpty) return null;
    _failed.remove(m.id);
    _stopped.remove(m.id);
    final waits = _jobs[m.id];
    if (waits != null) {
      waits.may = null;
      if (_line.remove(waits)) unawaited(_run(waits));
      return waits.done.future;
    }
    final job = _add(m, null);
    unawaited(_run(job));
    return job.done.future;
  }

  /// the same, as a file under its real name (another app, or a player, goes by its ending)
  Future<String?> open(ApiMessage m) async {
    final here = await bring(m), named = _file(m);
    if (here == null || named == null) return null;
    final from = File.fromUri(Uri.parse(here));
    if (from.path != named.path && !named.existsSync()) await ExpiryService.keepFile(m.id, _name(m), from);
    return named.path;
  }

  _Job _add(ApiMessage m, bool Function()? may) {
    final job = _jobs[m.id] = _Job(m, _transfers.begin(m.id, step: OcStep.moving), may);
    job.done.future.ignore();   // (who asked hears of it; one that came by itself has nobody)
    unawaited(job.watch.stopped.then((_) {
      _stopped.add(m.id);
      if (_line.remove(job)) _end(job, null);
    }));
    notifyListeners();
    return job;
  }

  void _next() {
    while (_busy < atOnce && _line.isNotEmpty) {
      final job = _line.removeLast();
      if (job.may?.call() ?? true) {
        _busy++;
        unawaited(_run(job).whenComplete(() {
          _busy--;
          _next();
        }));
      } else {
        _end(job, null);   // (on mobile data meanwhile: it waits for a tap)
      }
    }
  }

  Future<void> _run(_Job job) async {
    final m = job.m, u = _url(m);
    try {
      if (_sealed(u)) {
        if (await _e2ee.openSealed(u, watch: job.watch) == null) throw const FormatException('not here');
      } else {
        final api = locator<ApiService>();
        final bytes = await OcFileCrypto.openAway(await api.download(api.fileUrl(u), watch: job.watch), sha: m.video?.sha256 ?? m.doc?.sha256);
        if (job.watch.isStopped) throw const OcStopped();
        if (bytes.isEmpty) throw const FormatException('empty');
        await ExpiryService.keepCopy(m.id, _name(m), bytes);
        if (_gone.contains(m.id)) await ExpiryService.dropCopies({m.id});   // (deleted while it came)
      }
      _end(job, at(m));
    } on OcStopped {
      _end(job, null);
    } catch (e) {
      _log.warn('files: ${m.id} did not come', e);
      _failed.add(m.id);
      _end(job, null, e);
    }
  }

  void _end(_Job job, String? here, [Object? error]) {
    if (_jobs[job.m.id] == job) _jobs.remove(job.m.id);
    _transfers.end(job.m.id, job.watch);
    if (!job.done.isCompleted) error == null ? job.done.complete(here) : job.done.completeError(error);
    notifyListeners();
  }

  // ---- mine: kept as I sent it, so that I never download it ----
  final _keeping = <String, Future<void>>{};

  /// my file [bytes] of the message now called [id] on the server
  void keepMine(String id, String name, List<int> bytes) {
    _keeping[id] = ExpiryService.keepCopy(id, name, bytes).then<void>((_) {}, onError: (Object e) => _log.warn('files: mine not kept', e)).whenComplete(() {
      _keeping.remove(id);
      notifyListeners();
    });
  }

  static String mineName(OcFileKind kind, String? name) => switch (kind) { OcFileKind.photo => 'photo.jpg', OcFileKind.video => 'video.mp4', OcFileKind.voice => 'voice.m4a', OcFileKind.doc => name ?? 'file' };

  // ---- leaving the phone ----
  final _gone = <String>{};

  /// these messages are gone: what was still coming isn't kept
  void forget(Set<String> ids) {
    for (final id in ids) {
      if (_jobs[id] case final job?) {
        _gone.add(id);
        job.watch.stop();
      }
      _failed.remove(id);
      _stopped.remove(id);
    }
  }

  /// remove them to free space: they come back on a tap only
  Future<void> free(Set<String> ids) async {
    await ExpiryService.dropCopies(ids, mark: true);
    notifyListeners();
  }
}

class _Job {
  _Job(this.m, this.watch, this.may);
  final ApiMessage m;
  final OcWatch watch;

  /// it comes by itself: as long as this says so (null: asked with a tap)
  bool Function()? may;
  final done = Completer<String?>();
}
