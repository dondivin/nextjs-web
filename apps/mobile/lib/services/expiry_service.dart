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
import 'sync_service.dart';

/// Disappearing messages, on the phone: erases each one when its time comes (`exp`), offline too, without waiting for
/// the server. Runs when the app starts, when it comes back, and at the next message's time. The database takes the
/// message out with what it said; ChatService and E2eeService hear of it (OcDatabase.erased); copies made to open a
/// file in another app go here.
class ExpiryService with WidgetsBindingObserver {
  final _log = locator<LoggerService>();
  MessageRepository get _messages => locator<SyncService>().messages;

  /// copies of files opened in another app: `<message id>/<its name>` (tests: a temporary folder)
  static Future<Directory> Function() openDir = () async => Directory('${(await getTemporaryDirectory()).path}/oc-open');

  /// Where the file [name] of message [id] is copied to. The other app shows this name: it is the one the file was sent with.
  static Future<File> copyOf(String id, String name) async => File('${(await openDir()).path}/${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}/${safeName(name)}');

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

  static Future<File> keepCopy(String id, String name, List<int> bytes) async {
    final f = await copyOf(id, name);
    await f.parent.create(recursive: true);
    return f.writeAsBytes(bytes, flush: true);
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
      final dir = await openDir();
      if (!dir.existsSync()) return;
      for (final f in dir.listSync(recursive: true, followLinks: false).whereType<File>()) {
        if (!e.ids.contains(messageOf(f, dir))) continue;
        await f.delete();
        if (f.parent.path != dir.path && f.parent.listSync().isEmpty) await f.parent.delete();
      }
    } catch (err) {
      _log.warn('expiry: opened copies not deleted', err);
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
