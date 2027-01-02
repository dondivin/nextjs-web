import 'dart:convert';

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import '../models/chat_room.dart';
import 'db/oc_repositories.dart';
import 'logger_service.dart';
import 'storage_service.dart';

/// I5: the messages I saved, as they read (also those of encrypted chats). On my phones only: the server keeps texts encrypted, so it can't
/// hold a copy. Kept in the phone's encrypted database (SavedRepository), each with the account it belongs to: they stay when I
/// sign out, and nobody else who signs in here sees them. In memory too, so the screens read them at once. Screens go through ChatService.
class SavedService with ListenableServiceMixin {
  final _log = locator<LoggerService>(), _storage = locator<StorageService>();
  SavedRepository get _repo => SavedRepository();

  String? _uid;
  List<OcSaved> _list = const [];
  Future<void>? _reading;

  /// the last ones first (none until they are read: [ready])
  List<OcSaved> get all => _list;

  /// [uid]'s from now on
  Future<void> open(String uid) {
    if (_uid != uid) {
      _uid = uid;
      _list = const [];
      _reading = null;
    }
    return ready;
  }

  /// They are read: wait for it before changing them, or doing something that depends on what is **not** saved (a backup, files deleted to
  /// free space). Throws when the database can't be read; asked again, it tries again.
  Future<void> get ready => _reading ??= _read(_uid).onError((Object e, StackTrace s) {
        _reading = null;
        Error.throwWithStackTrace(e, s);
      });

  Future<void> _read(String? uid) async {
    if (uid == null) return;
    await _bringOld(uid);
    final list = [for (final j in await _repo.all(uid)) ?_parsed(j)];
    if (_uid != uid) return;
    _list = list;
    notifyListeners();
  }

  /// Until 2 January 2027 they were in the preferences, in plain text (and so in Google's and Apple's backup of the phone), without saying whose:
  /// they go to who is signed in now. The old copy goes once the database has them.
  Future<void> _bringOld(String uid) async {
    final raw = _storage.read(OcStorageKeys.saved);
    if (raw == null) return;
    var old = const <Object?>[];
    try {
      old = jsonDecode(raw) as List<Object?>;
    } catch (e) {
      _log.warn('saved: the old list is damaged', e);
    }
    await _repo.put(uid, [for (final j in old) if (j is Map) ?_parsed(j.cast<String, Object?>())], onlyNew: true);
    await _storage.write(OcStorageKeys.saved, null);
  }

  OcSaved? _parsed(Map<String, Object?> j) {
    try {
      return OcSaved.fromJson(j);
    } catch (e) {
      _log.warn('saved: one can not be read', e);
      return null;
    }
  }

  /// [x] null: no longer saved
  Future<void> set(String messageId, OcSaved? x) async {
    await ready;
    final uid = _uid;
    if (uid == null) return;
    x == null ? await _repo.remove(uid, messageId) : await _repo.put(uid, [x]);
    if (_uid == uid) _show([for (final s in _list) if (s.message.id != messageId) s, ?x]);
  }

  /// what a backup holds: added to what is here (which wins)
  Future<void> add(List<Object?> from) async {
    await ready;
    final uid = _uid, have = {for (final s in _list) s.message.id};
    if (uid == null) return;
    final read = [for (final j in from) if (j is Map) ?_parsed(j.cast<String, Object?>())];
    final more = [for (final x in read) if (have.add(x.message.id)) x];
    await _repo.put(uid, more, onlyNew: true);
    if (_uid == uid) _show([..._list, ...more]);
  }

  void _show(List<OcSaved> list) {
    _list = list..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    notifyListeners();
  }

  /// signed out: they stay on the phone, for when I come back
  void reset() {
    _uid = null;
    _list = const [];
    _reading = null;
  }

  /// the account is deleted: nobody can ever see them again
  Future<void> forget() async {
    final uid = _uid;
    reset();
    if (uid == null) return;
    try {
      await _repo.clear(uid);
    } catch (e) {
      _log.warn('saved: not deleted with the account', e);
    }
  }
}
