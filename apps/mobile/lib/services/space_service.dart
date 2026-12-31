import 'dart:async';
import 'dart:io';

import '../app/app.locator.dart';
import '../models/chat_room.dart';
import '../models/space.dart';
import 'chat_service.dart';
import 'data_service.dart';
import 'db/oc_repositories.dart';
import 'e2ee_service.dart';
import 'expiry_service.dart';
import 'logger_service.dart';

/// J11 The space each chat takes on this phone, and freeing it. What is on the phone: the opened files of encrypted
/// chats (E2eeService.mediaDir, named by their digest), copies made to open a file (ExpiryService.openDir,
/// `<message id>-<name>`), the messages, my files waiting to be sent, and temporary files (DataService). Photos of
/// chats that aren't encrypted are never kept: they are not counted.
class SpaceService {
  final _log = locator<LoggerService>();
  E2eeService get _e2ee => locator<E2eeService>();
  ChatService get _chat => locator<ChatService>();
  DataService get _data => locator<DataService>();

  /// a file no message names is left alone this long: its message may still be on its way
  static const settle = Duration(days: 1);

  Future<OcPhoneSpace> measure() async => (await _look()).space;

  /// Remove the [kinds] of files of [room] (server id) from this phone; the messages stay, and a tap downloads a file
  /// again. Files of saved messages stay, and so do those the server no longer has.
  Future<void> free(String room, Set<OcFileKind> kinds) async {
    final all = [for (final f in (await _look()).files) if (f.room == room && kinds.contains(f.kind) && f.canGo) f];
    await _e2ee.free({for (final f in all) ?f.sha});
    for (final f in all) {
      if (f.sha == null) await _delete(f.file);
    }
  }

  /// temporary files, and opened files no message needs any more
  Future<void> clear() async {
    final x = await _look();
    await _data.clearCache(keep: x.copies);
    for (final f in x.loose) {
      await _delete(f);
    }
  }

  Future<void> _delete(File f) async {
    try {
      if (f.existsSync()) await f.delete();
    } catch (e) {
      _log.warn('space: file not deleted', e);
    }
  }

  Future<List<(File, FileStat)>> _filesIn(Directory dir, {bool recursive = false}) async {
    final out = <(File, FileStat)>[];
    try {
      if (!dir.existsSync()) return out;
      await for (final f in dir.list(recursive: recursive, followLinks: false)) {
        if (f is! File) continue;
        final s = await f.stat();
        if (s.type == FileSystemEntityType.file) out.add((f, s));   // (it may have gone meanwhile)
      }
    } catch (e) {
      _log.warn('space: folder not read', e);
    }
    return out;
  }

  Future<({OcPhoneSpace space, List<_Found> files, List<File> loose, Set<String> copies})> _look() async {
    final repo = SpaceRepository();
    final media = await E2eeService.mediaDir();
    final here = {for (final (f, s) in await _filesIn(media)) f.uri.pathSegments.last: (f, s)};
    final known = await repo.files();
    final saved = _chat.savedFiles;
    final found = <_Found>[], counted = <String>{}, kindOf = <String, OcFileKind>{};
    for (final k in known) {
      kindOf[k.id] = k.kind;
      final x = here[k.sha];
      if (x == null || !counted.add(k.sha)) continue;   // (an edit names the same file again)
      found.add((room: k.room, kind: k.kind, file: x.$1, bytes: x.$2.size, sha: k.sha, canGo: !k.gone && !saved.contains(k.sha)));
    }

    // copies made to open a video or a document
    final copies = <String>{};
    Directory? open;
    try {
      open = await ExpiryService.openDir();
    } catch (e) {
      _log.warn('space: no folder of opened copies', e);
    }
    if (open != null) {
      final list = await _filesIn(open, recursive: true), dir = open;
      String idOf(File f) => ExpiryService.messageOf(f, dir);
      final rooms = await repo.rooms({for (final (f, _) in list) idOf(f)});
      for (final (f, s) in list) {
        final id = idOf(f), m = rooms[id];
        if (m == null) continue;   // (its message is gone: a temporary file)
        copies.add(f.path);
        found.add((room: m.room, kind: kindOf[id] ?? (m.video ? OcFileKind.video : OcFileKind.doc), file: f, bytes: s.size, sha: null, canGo: !m.gone));
      }
    }

    // the opened files no message names: old ones can go, the others are arriving, or belong to a saved message
    final loose = <File>[];
    var looseBytes = 0, other = 0;
    final old = DateTime.now().subtract(settle);
    for (final e in here.entries) {
      if (counted.contains(e.key)) continue;
      if (saved.contains(e.key) || e.value.$2.modified.isAfter(old)) {
        other += e.value.$2.size;
      } else {
        loose.add(e.value.$1);
        looseBytes += e.value.$2.size;
      }
    }
    for (final (_, s) in await _filesIn(Directory('${media.path}/stories'))) {
      other += s.size;
    }

    final files = <String, Map<OcFileKind, OcSpacePart>>{};
    for (final f in found) {
      (files[f.room] ??= {}).update(f.kind, (p) => p.add(f.bytes, canGo: f.canGo), ifAbsent: () => const OcSpacePart().add(f.bytes, canGo: f.canGo));
    }
    final texts = await repo.texts(), waiting = <String, int>{};
    // (the send queue names chats as the app does)
    for (final e in (await repo.waiting()).entries) {
      waiting[OcRoomIds.stored(e.key, uid: _chat.uid)] = e.value;
    }
    final rooms = [
      for (final r in {...files.keys, ...texts.keys, ...waiting.keys})
        OcRoomSpace(room: r, files: files[r] ?? const {}, text: texts[r] ?? 0, waiting: waiting[r] ?? 0),
    ]..sort((a, b) => b.bytes.compareTo(a.bytes));
    final temp = await _data.cacheSize(except: copies).catchError((Object _) => 0);
    return (space: OcPhoneSpace(rooms: rooms, temp: temp + looseBytes, other: other), files: found, loose: loose, copies: copies);
  }
}

/// a file found on the phone; [sha] null: a copy made to open it
typedef _Found = ({String room, OcFileKind kind, File file, int bytes, String? sha, bool canGo});
