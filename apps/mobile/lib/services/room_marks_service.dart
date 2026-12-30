import 'dart:async';

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import 'db/oc_repositories.dart';
import 'logger_service.dart';

/// What I leave on my chats (on my phones only, never on the server): the text I didn't send (a draft), "marked as unread", and up to when
/// I cleared a chat. Kept in the phone's encrypted database (RoomMarkRepository) and in memory, so the list reads it
/// at once. ChatService applies it; screens go through ChatService. In the backup too ([toBackup]).
class RoomMarksService with ListenableServiceMixin {
  RoomMarksService() {
    listenToReactiveValues([_version]);
  }

  final _version = ReactiveValue<int>(0);
  final _log = locator<LoggerService>();
  RoomMarkRepository get _repo => RoomMarkRepository();

  var _drafts = <String, String>{};
  var _unread = <String>{};
  var _cleared = <String, int>{};

  /// read them from the phone (once its chat is open)
  Future<void> load() async {
    final x = await _repo.load();
    _drafts = x.drafts;
    _unread = x.unread;
    _cleared = x.cleared;
    _version.value++;
  }

  /// signed out (the database is emptied with the rest)
  void reset() {
    _drafts = {};
    _unread = {};
    _cleared = {};
  }

  // ---- drafts, by the app's room id ----
  String draft(String room) => _drafts[room] ?? '';

  /// keep what is in the box ('' = nothing). The screens hear of it a moment later: it is called while one closes.
  Future<void> setDraft(String room, String text) async {
    final value = text.trim().isEmpty ? '' : text;
    if (draft(room) == value) return;
    value.isEmpty ? _drafts.remove(room) : _drafts[room] = value;
    scheduleMicrotask(() => _version.value++);
    await _guard(() => _repo.saveDrafts(_drafts));
  }

  // ---- marked as unread, by the app's room id ----
  bool isUnread(String room) => _unread.contains(room);

  Future<void> setUnread(String room, bool on) async {
    if (isUnread(room) == on) return;
    on ? _unread.add(room) : _unread.remove(room);
    _version.value++;
    await _guard(() => _repo.saveUnread(_unread));
  }

  // ---- cleared chats, by the server's room id ----
  /// messages of [serverRoom] up to this time (ms) are gone from this phone (0: never cleared)
  int clearedTo(String serverRoom) => _cleared[serverRoom] ?? 0;

  /// [keepFiles]: digests of the files that stay (saved messages)
  Future<void> clear(String serverRoom, int to, {Set<String> keepFiles = const {}}) async {
    if (to <= clearedTo(serverRoom)) return;
    _cleared[serverRoom] = to;
    _version.value++;
    await _guard(() => _repo.clear(serverRoom, to, keepFiles: keepFiles));
  }

  // ---- the backup ----
  Map<String, Object?> toBackup() => {'drafts': _drafts, 'unread': _unread.toList(), 'cleared': _cleared};

  /// add what a backup holds; what this phone has already wins
  Future<void> addBackup(Map<String, Object?> from) async {
    for (final e in (from['cleared'] as Map? ?? const {}).entries) {
      await clear(e.key as String, (e.value as num).toInt());
    }
    for (final e in (from['drafts'] as Map? ?? const {}).entries) {
      _drafts.putIfAbsent(e.key as String, () => e.value as String);
    }
    _unread.addAll((from['unread'] as List? ?? const []).cast<String>());
    _version.value++;
    await _guard(() async {
      await _repo.saveDrafts(_drafts);
      await _repo.saveUnread(_unread);
    });
  }

  Future<void> _guard(Future<void> Function() write) async {
    try {
      await write();
    } catch (e) {
      _log.warn('chat: marks not kept', e);
    }
  }
}
