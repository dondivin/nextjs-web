import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../app/app.locator.dart';
import 'db/oc_database.dart' show OcErased;
import 'db/oc_repositories.dart';
import 'e2ee_service.dart';
import 'logger_service.dart';
import 'message_files_service.dart';
import 'oc_no_backup.dart';
import 'sync_service.dart';

/// Disappearing messages, on the phone: erases each one when its time comes (`exp`), offline too, without waiting for
/// the server. Runs when the app starts, when it comes back, and at the next message's time. The database takes the
/// message out with what it said; ChatService and E2eeService hear of it (OcDatabase.erased); their files
/// (MessageFilesService) are deleted here.
class ExpiryService with WidgetsBindingObserver {
  final _log = locator<LoggerService>();
  MessageRepository get _messages => locator<SyncService>().messages;

  /// the files of messages (MessageFilesService): `<message id>/<its name>` (tests: a temporary folder)
  static Future<Directory> Function() openDir = _ownDir;

  /// (the phone may empty its temporary folder by itself: they were there until 2 January 2027, and are taken along)
  static Future<Directory> _ownDir() async {
    final dir = Directory('${(await getApplicationSupportDirectory()).path}/${OcNoBackup.messageFiles}');
    if (!dir.existsSync()) {
      await dir.parent.create(recursive: true);
      final old = Directory('${(await getTemporaryDirectory()).path}/oc-open');
      try {
        if (old.existsSync()) await old.rename(dir.path);
      } on FileSystemException {
        // (they are downloaded again)
      }
    }
    return OcNoBackup.keepOut(dir);
  }

  /// in the folder of a message whose file was removed to free space
  static const freedMark = '.freed';

  static File fileIn(Directory dir, String id, String name, {bool safe = true}) => File('${dir.path}/${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}/${safe ? safeName(name) : name}');

  /// Where the file [name] of message [id] is. Another app that opens it shows this name: it is the one the file was sent with.
  static Future<File> copyOf(String id, String name) async => fileIn(await openDir(), id, name);

  /// [name] as a file can be called: no folder in it, not hidden, not too long (its ending stays: it says what opens it)
  static String safeName(String name) {
    final clean = name.replaceAll(RegExp(r'[\x00-\x1f\x7f/\\:*?"<>|]'), '_').trim().replaceFirst(RegExp(r'^\.+'), '');
    if (clean.isEmpty) return 'file';
    final dot = clean.lastIndexOf('.'), end = dot > 0 && clean.length - dot <= 10 ? clean.substring(dot) : '';
    return '${String.fromCharCodes(clean.substring(0, clean.length - end.length).runes.take(60))}$end';
  }

  /// the message a copy [f] in [open] belongs to (before 31 December 2026 they were all in one folder: `<message id>-<name>`)
  static String messageOf(File f, Directory open) =>
      f.parent.path == open.path ? f.uri.pathSegments.last.split('-').first : f.parent.uri.pathSegments.lastWhere((x) => x.isNotEmpty);

  static Future<File> keepCopy(String id, String name, List<int> bytes) => _keep(id, name, (half) => half.writeAsBytes(bytes, flush: true));
  static Future<File> keepFile(String id, String name, File from) => _keep(id, name, (half) => from.copy(half.path));

  static Future<File> _keep(String id, String name, Future<File> Function(File half) write) async {
    final dir = await openDir(), f = fileIn(dir, id, name), freed = fileIn(dir, id, freedMark, safe: false);
    await f.parent.create(recursive: true);
    // (written aside first: a half one is never shown)
    final kept = await (await write(File('${f.path}.half'))).rename(f.path);
    if (freed.existsSync()) await freed.delete();
    return kept;
  }

  /// take the files of these messages off the phone; [mark]: and remember that it was to free space
  static Future<void> dropCopies(Set<String> ids, {bool mark = false}) async {
    final dir = await openDir();
    if (!dir.existsSync()) return;
    for (final f in dir.listSync(recursive: true, followLinks: false).whereType<File>()) {
      if (!ids.contains(messageOf(f, dir))) continue;
      await f.delete();
      if (!mark && f.parent.path != dir.path && f.parent.listSync().isEmpty) await f.parent.delete();
    }
    if (!mark) return;
    for (final id in ids) {
      await (await fileIn(dir, id, freedMark, safe: false).create(recursive: true)).writeAsString('');
    }
  }

  /// a phone may sleep through a long timer: looked at again at least this often
  static const longest = Duration(hours: 1);

  bool _started = false;
  Timer? _timer;
  int? _next;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    locator<E2eeService>().watch();
    _messages.erased.listen((e) => unawaited(_deleteCopies(e)));
    _messages.expiring.listen((at) {
      if (_next == null || at < _next!) _plan(at);
    });
    unawaited(sweep());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(sweep());
  }

  Future<void>? _running;

  /// erase what is due, then wait for the next one
  Future<void> sweep() => _running ??= _sweep().whenComplete(() => _running = null);

  Future<void> _sweep() async {
    try {
      final ids = await _messages.expired();
      if (ids.isNotEmpty) await _messages.remove(ids);
      _plan(await _messages.nextExpiry());
    } catch (e) {
      _log.warn('expiry: messages not erased', e);
      _plan(ocNow() + 60 * 1000);
    }
  }

  void _plan(int? at) {
    _timer?.cancel();
    _next = at;
    _timer = at == null ? null : Timer(Duration(milliseconds: min(max(0, at - ocNow()) + 20, longest.inMilliseconds)), () => unawaited(sweep()));
  }

  Future<void> _deleteCopies(OcErased e) async {
    try {
      locator<MessageFilesService>().forget(e.ids);
      await dropCopies(e.ids);
    } catch (err) {
      _log.warn('expiry: files of messages not deleted', err);
    }
  }

  /// signed out, or someone else signed in: the opened files go, and the copies of them
  Future<void> forgetFiles() async {
    await locator<E2eeService>().forgetFiles();
    try {
      final dir = await openDir();
      if (dir.existsSync()) await dir.delete(recursive: true);
    } catch (e) {
      _log.warn('expiry: opened copies not deleted', e);
    }
  }

  /// tests: stop waiting
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
