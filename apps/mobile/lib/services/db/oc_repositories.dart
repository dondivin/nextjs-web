import 'dart:convert';

import 'package:drift/drift.dart';

import '../../app/app.locator.dart';
import '../../models/chat_room.dart';
import '../../models/space.dart';
import '../../models/translation.dart';
import '../../models/voice_text.dart';
import '../api/generated/api_models.g.dart';
import '../e2ee/oc_sealed.dart';
import 'oc_database.dart';

/// The repositories: the only code that reads or writes the chat kept on the phone. Services use them; screens never
/// do (they read ChatService). Each one works inside a caller's transaction too (`OcDatabase.transaction`).

/// [next] with the dates [had] already has: a message never moves, whatever a later copy of it says. The server's
/// time is fixed once a copy of the server is here (it carries `up`); the time I wrote it as soon as it is known
/// (unless it can't be right: later than its arrival, a phone with a wrong clock).
ApiMessage keepDates(ApiMessage had, ApiMessage next) {
  final ts = had.up != null ? had.ts : next.ts;
  final wrote = had.sentAt, sentAt = wrote != null && wrote <= ts + 5 * 60 * 1000 ? wrote : next.sentAt;
  return ts == next.ts && sentAt == next.sentAt ? next : ApiMessage.fromJson({...next.toJson(), 'ts': ts, 'sentAt': sentAt});
}

/// Whether [m] went with a chat cleared up to [to] (ms). A message of mine still on its way, or just sent (the server's
/// copy, with its own time, isn't here yet), never did.
bool ocCleared(ApiMessage m, int to) => m.ts <= to && !m.id.startsWith('local-') && !(m.up == null && m.clientId != null);

/// the phone's clock (ms); tests move it
int Function() ocNow = () => DateTime.now().millisecondsSinceEpoch;

/// Whether the time of a disappearing message has come: it is never shown again, even before it is erased.
bool ocExpired(ApiMessage m) => m.exp != null && m.exp! <= ocNow();

/// Take messages out of the phone, inside the caller's transaction: the messages, what the sealed ones said, and their
/// copies in the kept `hello` and the kept pinned messages. The answer goes to [OcDatabase.erased] once it is written.
Future<OcErased> _erase(OcDatabase db, Set<String> ids) async {
  final files = <String>{}, list = ids.toList();
  for (var i = 0; i < list.length; i += 500) {
    final part = list.skip(i).take(500).toList();
    files.addAll(_filesOf(await (db.select(db.e2eePlain)..where((t) => t.id.isIn(part))).get()));
    await (db.delete(db.e2eePlain)..where((t) => t.id.isIn(part))).go();
    await (db.delete(db.messages)..where((t) => t.id.isIn(part))).go();
    await (db.delete(db.voiceTexts)..where((t) => t.id.isIn(part))).go();
    await (db.delete(db.messageTranslations)..where((t) => t.id.isIn(part))).go();
  }
  for (final r in await (db.select(db.keyValues)..where((t) => t.key.equals('hello') | t.key.like('kept:pins:%'))).get()) {
    if (!list.any(r.value.contains)) continue;
    final next = jsonEncode(_without(jsonDecode(r.value), ids));
    if (next != r.value) await (db.update(db.keyValues)..where((t) => t.key.equals(r.key))).write(KeyValuesCompanion(value: Value(next)));
  }
  return (ids: ids, files: files);
}

/// the attachments that opened messages name, by their digest
Set<String> _filesOf(Iterable<OcPlainRow> rows) => {
      for (final r in rows)
        if (jsonDecode(r.json) case final Map<Object?, Object?> j)
          for (final f in j.values)
            if (f case {'sha': final String sha} when sha.isNotEmpty) sha,
    };

/// [json] with the messages of [ids] left out of its lists
Object? _without(Object? json, Set<String> ids) => switch (json) {
      final List<Object?> l => [for (final x in l) if (!(x is Map && x.containsKey('ts') && ids.contains(x['id']))) _without(x, ids)],
      final Map<Object?, Object?> m => {for (final e in m.entries) e.key as String: _without(e.value, ids)},
      _ => json,
    };

/// Messages from the server, by the server's room id.
class MessageRepository {
  MessageRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  /// Add or replace (its dates stay: [keepDates]); a deleted one is removed, one of a cleared chat is left out.
  /// [changes]: what came live or from `sync`, not a page of history. A change (a reaction, a pin) to a message older
  /// than all this phone holds of that chat is then left out: kept alone it would make a hole, and scrolling up would
  /// jump over the messages between. It comes with its page of history.
  /// [onlyNew]: left out when this phone has a copy already (mine, made here when the server says it is sent: the server's copy, which
  /// alone knows where its file is, may have come first).
  Future<void> put(Iterable<ApiMessage> list, {bool changes = false, bool onlyNew = false}) async {
    var keep = <ApiMessage>[];
    final gone = <String>[];
    for (final m in list) {
      if (m.id.startsWith('local-')) continue;   // (mine on its way: in the send queue)
      if (m.deleted == true || ocExpired(m)) {
        gone.add(m.id);
      } else {
        keep.add(m);
      }
    }
    if (keep.isEmpty && gone.isEmpty) return;
    OcErased? erased;
    await _db.transaction(() async {
      if (gone.isNotEmpty) erased = await _erase(_db, gone.toSet());
      final cleared = await RoomMarkRepository(_db).cleared();
      if (cleared.isNotEmpty) keep = [for (final m in keep) if (!ocCleared(m, cleared[m.room] ?? 0)) m];
      final had = <String, ApiMessage>{};
      for (var i = 0; i < keep.length; i += 500) {
        final ids = [for (final m in keep.skip(i).take(500)) m.id];
        for (final r in await (_db.select(_db.messages)..where((t) => t.id.isIn(ids))).get()) {
          if (_decode(r.json) case final m?) had[r.id] = m;
        }
      }
      if (onlyNew) keep = [for (final m in keep) if (!had.containsKey(m.id)) m];
      if (changes) {
        final first = <String, int?>{};
        for (final room in {for (final m in keep) if (!had.containsKey(m.id)) m.room}) {
          final min = _db.messages.ts.min();
          first[room] = (await (_db.selectOnly(_db.messages)..addColumns([min])..where(_db.messages.room.equals(room))).getSingle()).read(min);
        }
        keep = [for (final m in keep) if (had.containsKey(m.id) || m.ts >= (first[m.room] ?? 0)) m];
      }
      await _db.batch((b) {
        for (final x in keep) {
          final before = had[x.id], m = before == null ? x : keepDates(before, x);
          final up = m.up;
          final row = MessagesCompanion.insert(id: m.id, room: m.room, ts: m.ts, up: Value(up ?? 0), json: jsonEncode(m.toJson()));
          // same id: replaced only by a copy at least as new (a copy without a stamp always: it can't be compared)
          b.insert(_db.messages, row, onConflict: DoUpdate<$MessagesTable, OcMessageRow>((_) => row, where: (old) => up == null ? const Constant(true) : old.up.isSmallerOrEqualValue(up)));
        }
      });
      // (a view-once photo that is over: its key is of no use any more)
      final over = [for (final m in keep) if (m.once?.over == true) m.id];
      if (over.isNotEmpty) await (_db.delete(_db.e2eePlain)..where((t) => t.id.isIn(over))).go();
    });
    if (erased case final e?) _db.erased.add(e);
    final next = [for (final m in keep) ?m.exp];
    if (next.isNotEmpty) _db.expiring.add(next.reduce((a, b) => a < b ? a : b));
    _db.messageChanges.add({for (final m in list) if (!m.id.startsWith('local-')) m.room});
  }

  /// gone for everyone: out of the phone, with what they said and their files
  Future<void> remove(Iterable<String> ids) async {
    final list = ids.toList();
    if (list.isEmpty) return;
    final rooms = {for (final r in await (_db.selectOnly(_db.messages)..addColumns([_db.messages.room])..where(_db.messages.id.isIn(list))).get()) r.read(_db.messages.room)!};
    _db.erased.add(await _db.transaction(() => _erase(_db, list.toSet())));
    if (rooms.isNotEmpty) _db.messageChanges.add(rooms);
  }

  // ---- disappearing messages ----
  /// (a sealed message opened here carries the time too: its row may outlive the message's, e.g. from a backup)
  static const _times = r"SELECT id, json_extract(json, '$.exp') AS exp FROM messages UNION ALL SELECT id, json_extract(json, '$.exp') FROM e2ee_plain";

  /// the messages whose time has come
  Future<Set<String>> expired() async => {
        for (final r in await _db.customSelect('SELECT DISTINCT id FROM ($_times) WHERE exp <= ?', variables: [Variable.withInt(ocNow())]).get()) r.read<String>('id'),
      };

  /// when the next one goes (ms; null: none waits)
  Future<int?> nextExpiry() async =>
      (await _db.customSelect('SELECT min(exp) AS at FROM ($_times) WHERE exp > ?', variables: [Variable.withInt(ocNow())]).getSingle()).readNullable<int>('at');

  /// messages gone from the phone for good
  Stream<OcErased> get erased => _db.erased.stream;

  /// a message that will disappear was stored (when: ms)
  Stream<int> get expiring => _db.expiring.stream;

  /// the rooms whose messages just changed here (server room ids)
  Stream<Set<String>> get changes => _db.messageChanges.stream;

  /// one room's messages as kept, oldest first: from [since] on (what the screen already holds), else the newest
  /// [limit]
  Future<List<ApiMessage>> inRoom(String room, {int? since, int limit = 100}) async {
    final q = _db.select(_db.messages)..where((t) => since == null ? t.room.equals(room) : t.room.equals(room) & t.ts.isBiggerOrEqualValue(since));
    if (since == null) {
      q
        ..orderBy([(t) => OrderingTerm.desc(t.ts)])
        ..limit(limit);
      return [for (final r in (await q.get()).reversed) ?_decode(r.json)];
    }
    q.orderBy([(t) => OrderingTerm.asc(t.ts)]);
    return [for (final r in await q.get()) ?_decode(r.json)];
  }

  /// those of these messages that are kept here
  Future<List<ApiMessage>> byIds(Iterable<String> ids) async => [
        for (final part in _parts(ids.toSet().toList()))
          for (final r in await (_db.select(_db.messages)..where((t) => t.id.isIn(part))).get()) ?_decode(r.json),
      ];

  /// (a query takes only so many values)
  static Iterable<List<String>> _parts(List<String> ids) sync* {
    for (var i = 0; i < ids.length; i += 500) {
      yield ids.skip(i).take(500).toList();
    }
  }

  /// the newest [perRoom] messages of every room, oldest first per room (keyed by the server's room id)
  Future<Map<String, List<ApiMessage>>> recent({int perRoom = 100}) async {
    final rows = await _db.customSelect(
      'SELECT json FROM (SELECT json, room, ts, ROW_NUMBER() OVER (PARTITION BY room ORDER BY ts DESC) AS n FROM messages) '
      'WHERE n <= ? ORDER BY room, ts',
      variables: [Variable.withInt(perRoom)],
      readsFrom: {_db.messages},
    ).get();
    final out = <String, List<ApiMessage>>{};
    for (final r in rows) {
      final m = _decode(r.read<String>('json'));
      if (m != null) (out[m.room] ??= []).add(m);
    }
    return out;
  }

  /// one room's messages older than [before], newest [limit], oldest first
  Future<List<ApiMessage>> older(String room, int before, {int limit = 40}) async {
    final rows = await (_db.select(_db.messages)
          ..where((t) => t.room.equals(room) & t.ts.isSmallerThanValue(before))
          ..orderBy([(t) => OrderingTerm.desc(t.ts)])
          ..limit(limit))
        .get();
    return [for (final r in rows.reversed) ?_decode(r.json)];
  }

  Future<int> count() => _db.messages.count().getSingle();

  /// Messages whose text holds [needle] (any case, for plain letters), newest first: plain ones by their own text,
  /// sealed ones by the text opened on this phone (they carry none on the server's copy). The phone's own search,
  /// like WhatsApp's: no server, no wait.
  Future<List<ApiMessage>> search(String needle, {int limit = 200}) async {
    final like = '%${_likeEscape(needle)}%';
    final rows = await _db.customSelect(
      r"SELECT json, ts FROM ("
      r"SELECT m.json AS json, m.ts AS ts FROM messages m WHERE json_extract(m.json, '$.text') LIKE ?1 ESCAPE '!' "
      r"UNION SELECT m.json, m.ts FROM messages m JOIN e2ee_plain p ON p.id = m.id "
      r"WHERE p.state = 'ok' AND json_extract(p.json, '$.text') LIKE ?1 ESCAPE '!'"
      r") ORDER BY ts DESC LIMIT ?2",
      variables: [Variable.withString(like), Variable.withInt(limit)],
      readsFrom: {_db.messages, _db.e2eePlain},
    ).get();
    return [for (final r in rows) ?_decode(r.read<String>('json'))];
  }

  static String _likeEscape(String s) => s.replaceAll('!', '!!').replaceAll('%', '!%').replaceAll('_', '!_');

  static ApiMessage? _decode(String json) {
    try {
      final m = ApiMessage.fromJson(jsonDecode(json) as Map<String, Object?>);
      return ocExpired(m) ? null : m;
    } catch (_) {
      return null;   // (written by an older version of the app: skipped)
    }
  }
}

/// the message [id] is kept on this phone
Future<bool> _isHere(OcDatabase db, String id) async =>
    (await (db.selectOnly(db.messages)..addColumns([db.messages.id])..where(db.messages.id.equals(id))).get()).isNotEmpty;

/// Messages kept here in another language (TranslateService).
class TranslationRepository {
  TranslationRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  Future<Map<String, OcTranslation>> all() async => {
        for (final r in await _db.select(_db.messageTranslations).get())
          r.id: OcTranslation(source: r.source, text: r.words, to: r.lang, from: r.wasIn, google: r.google, open: r.open),
      };

  /// false: its message is no longer here (gone while it was translated), so nothing is kept
  Future<bool> put(String id, OcTranslation t) => _db.transaction(() async {
        if (!await _isHere(_db, id)) return false;
        await _db.into(_db.messageTranslations).insertOnConflictUpdate(
            MessageTranslationsCompanion.insert(id: id, source: t.source, words: t.text, lang: t.to, wasIn: t.from, google: t.google, open: Value(t.open)));
        return true;
      });

  Future<void> remove(String id) => (_db.delete(_db.messageTranslations)..where((t) => t.id.equals(id))).go();

  /// messages gone from the phone
  Stream<Set<String>> get erased => _db.erased.stream.map((e) => e.ids);
}

/// What the voice messages kept here say, once written down (VoiceTextService).
class VoiceTextRepository {
  VoiceTextRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  Future<Map<String, OcVoiceText>> all() async =>
      {for (final r in await _db.select(_db.voiceTexts).get()) r.id: OcVoiceText(lang: r.lang, text: r.words, open: r.open)};

  /// false: its message is no longer here (gone while it was written down), so nothing is kept
  Future<bool> put(String id, OcVoiceText t) => _db.transaction(() async {
        if (!await _isHere(_db, id)) return false;
        await _db.into(_db.voiceTexts).insertOnConflictUpdate(VoiceTextsCompanion.insert(id: id, lang: t.lang, words: t.text, open: Value(t.open)));
        return true;
      });

  /// messages gone from the phone
  Stream<Set<String>> get erased => _db.erased.stream.map((e) => e.ids);
}

/// Messages deleted "for me" (this phone only).
class HiddenRepository {
  HiddenRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  /// hide it here and drop the kept copy (what it said and its file too), in one write
  Future<void> hide(String id, String room) async {
    _db.erased.add(await _db.transaction(() async {
      await _db.into(_db.hiddenMessages).insertOnConflictUpdate(HiddenMessagesCompanion.insert(id: id, room: room, at: DateTime.now().millisecondsSinceEpoch));
      return _erase(_db, {id});
    }));
  }

  Future<Set<String>> ids() async => {for (final r in await _db.select(_db.hiddenMessages).get()) r.id};
}

/// What I leave on my chats (RoomMarksService): unsent texts and "marked as unread" by the app's room id, and up to
/// when a chat was cleared by the server's. Rows `mark:…` and `cleared:<room>` of KeyValues (wiped at sign-out).
class RoomMarkRepository {
  RoomMarkRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  static const _drafts = 'mark:drafts', _unread = 'mark:unread', _cleared = 'cleared:';

  Future<Map<String, String>> _rows(String prefix) async => {
        for (final r in await (_db.select(_db.keyValues)..where((t) => t.key.like('$prefix%'))).get()) r.key: r.value,
      };
  Future<void> _write(String key, String value) => _db.into(_db.keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: key, value: value));

  Future<Map<String, int>> cleared() async => {
        for (final e in (await _rows(_cleared)).entries) e.key.substring(_cleared.length): int.tryParse(e.value) ?? 0,
      };

  Future<({Map<String, String> drafts, Set<String> unread, Map<String, int> cleared})> load() async {
    final m = await _rows('mark:');
    return (
      drafts: (jsonDecode(m[_drafts] ?? '{}') as Map).cast<String, String>(),
      unread: (jsonDecode(m[_unread] ?? '[]') as List).cast<String>().toSet(),
      cleared: await cleared(),
    );
  }

  Future<void> saveDrafts(Map<String, String> d) => _write(_drafts, jsonEncode(d));
  Future<void> saveUnread(Set<String> rooms) => _write(_unread, jsonEncode(rooms.toList()));

  /// forget a chat's messages up to [to] (and what the sealed ones said), and remember it: [MessageRepository.put]
  /// leaves them out when the server sends them again. Their files go too, except [keepFiles] (of saved messages).
  Future<void> clear(String room, int to, {Set<String> keepFiles = const {}}) async {
    final gone = await _db.transaction(() async {
      await _write('$_cleared$room', '$to');
      final ids = _db.selectOnly(_db.messages)
        ..addColumns([_db.messages.id])
        ..where(_db.messages.room.equals(room) & _db.messages.ts.isSmallerOrEqualValue(to));
      final OcErased gone = (
        ids: {for (final r in await ids.get()) r.read(_db.messages.id)!},
        files: _filesOf(await (_db.select(_db.e2eePlain)..where((t) => t.id.isInQuery(ids))).get()).difference(keepFiles),
      );
      await (_db.delete(_db.e2eePlain)..where((t) => t.id.isInQuery(ids))).go();
      await (_db.delete(_db.voiceTexts)..where((t) => t.id.isInQuery(ids))).go();
      await (_db.delete(_db.messageTranslations)..where((t) => t.id.isInQuery(ids))).go();
      await (_db.delete(_db.messages)..where((t) => t.room.equals(room) & t.ts.isSmallerOrEqualValue(to))).go();
      return gone;
    });
    _db.erased.add(gone);
    _db.messageChanges.add({room});
  }
}

/// The messages I saved, by account (SavedService).
class SavedRepository {
  SavedRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  /// the last ones first
  Future<List<Map<String, Object?>>> all(String uid) async => [
        for (final r in await (_db.select(_db.savedMessages)..where((t) => t.uid.equals(uid))..orderBy([(t) => OrderingTerm.desc(t.at)])).get())
          (jsonDecode(r.json) as Map).cast<String, Object?>(),
      ];

  /// all or nothing; [onlyNew]: what is here already stays as it is
  Future<void> put(String uid, List<OcSaved> list, {bool onlyNew = false}) => _db.batch((b) => b.insertAll(
        _db.savedMessages,
        [for (final x in list) SavedMessagesCompanion.insert(uid: uid, id: x.message.id, at: x.savedAt, json: jsonEncode(x.toJson()))],
        mode: onlyNew ? InsertMode.insertOrIgnore : InsertMode.insertOrReplace,
      ));

  Future<void> remove(String uid, String id) => (_db.delete(_db.savedMessages)..where((t) => t.uid.equals(uid) & t.id.equals(id))).go();
  Future<void> clear(String uid) => (_db.delete(_db.savedMessages)..where((t) => t.uid.equals(uid))).go();
}

/// The chats with a wallpaper or a chat theme of their own, by the app's room id (WallpaperService): the rows `mark:walls`
/// and `mark:themes` of KeyValues (wiped at sign-out).
class ChatLookRepository {
  ChatLookRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  Future<Map<String, Object?>> walls() => _read('mark:walls');
  Future<void> saveWalls(Map<String, Object?> walls) => _write('mark:walls', walls);
  Future<Map<String, Object?>> themes() => _read('mark:themes');
  Future<void> saveThemes(Map<String, String> themes) => _write('mark:themes', themes);

  Future<Map<String, Object?>> _read(String key) async {
    final r = await (_db.select(_db.keyValues)..where((t) => t.key.equals(key))).getSingleOrNull();
    return r == null ? {} : (jsonDecode(r.value) as Map).cast<String, Object?>();
  }

  Future<void> _write(String key, Map<String, Object?> value) =>
      _db.into(_db.keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: key, value: jsonEncode(value)));
}

/// What the kept chat takes on this phone, by the server's room id (SpaceService adds the files' sizes).
class SpaceRepository {
  SpaceRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  static const _kinds = {'image': OcFileKind.photo, 'gif': OcFileKind.photo, 'video': OcFileKind.video, 'doc': OcFileKind.doc, 'voice': OcFileKind.voice};

  /// the attachments of the encrypted messages kept here
  Future<List<OcKeptFile>> files() async => [
        for (final r in await _db.customSelect(
          r"SELECT m.id, m.room, k.key AS kind, json_extract(k.value, '$.sha') AS sha, json_extract(m.json, '$.expired') IS NOT NULL AS gone "
          r"FROM e2ee_plain p JOIN messages m ON m.id = p.id, json_each(p.json) k "
          r"WHERE p.state = 'ok' AND k.key IN ('image', 'video', 'doc', 'voice') AND k.type = 'object'",
        ).get())
          if (r.readNullable<String>('sha') case final sha? when sha.isNotEmpty)
            (id: r.read<String>('id'), room: r.read<String>('room'), kind: _kinds[r.read<String>('kind')]!, sha: sha, gone: r.read<bool>('gone')),
      ];

  /// the chat of each message of [ids] that is here, and what its file is ([kind] null: encrypted, [files] knows)
  Future<Map<String, ({String room, OcFileKind? kind, bool gone})>> rooms(Set<String> ids) async {
    final out = <String, ({String room, OcFileKind? kind, bool gone})>{}, list = ids.toList();
    for (var i = 0; i < list.length; i += 500) {
      for (final r in await (_db.select(_db.messages)..where((t) => t.id.isIn(list.skip(i).take(500)))).get()) {
        final j = jsonDecode(r.json) as Map;
        out[r.id] = (room: r.room, kind: [for (final k in _kinds.entries) if (j[k.key] != null) k.value].firstOrNull, gone: j['expired'] != null);
      }
    }
    return out;
  }

  Future<Map<String, int>> _sizes(String sql) async => {
        for (final r in await _db.customSelect(sql).get()) r.read<String>('room'): r.read<int>('n'),
      };

  /// bytes of the messages, and of what the encrypted ones say
  Future<Map<String, int>> texts() => _sizes('SELECT room, sum(n) AS n FROM ('
      'SELECT room, length(CAST(json AS BLOB)) AS n FROM messages '
      'UNION ALL SELECT m.room, length(CAST(p.json AS BLOB)) FROM e2ee_plain p JOIN messages m ON m.id = p.id) GROUP BY room');

  /// bytes of my files waiting in the send queue, by the app's room id
  Future<Map<String, int>> waiting() => _sizes('SELECT room, sum(length(file)) AS n FROM outbox WHERE file IS NOT NULL GROUP BY room');
}

/// People, as the server sent them.
class ProfileRepository {
  ProfileRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  Future<void> put(Map<String, ApiProfile> p) async {
    if (p.isEmpty) return;
    await _db.batch((b) => b.insertAllOnConflictUpdate(_db.profiles, [
          for (final e in p.entries) ProfilesCompanion.insert(id: e.key, json: jsonEncode(e.value.toJson())),
        ]));
  }

  Future<Map<String, ApiProfile>> all() async {
    final out = <String, ApiProfile>{};
    for (final r in await _db.select(_db.profiles).get()) {
      try {
        out[r.id] = ApiProfile.fromJson(jsonDecode(r.json) as Map<String, Object?>);
      } catch (_) {}
    }
    return out;
  }
}

/// The sync position and whose data this is.
class SyncStateRepository {
  SyncStateRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  static const _cursor = 'cursor', _owner = 'owner';

  Future<String?> _read(String key) async => (await (_db.select(_db.keyValues)..where((t) => t.key.equals(key))).getSingleOrNull())?.value;
  Future<void> _write(String key, String value) => _db.into(_db.keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: key, value: value));

  /// where the next `sync` starts (null: not yet; `hello` gives the first one)
  Future<int?> cursor() async => int.tryParse(await _read(_cursor) ?? '');
  Future<void> setCursor(int c) => _write(_cursor, '$c');

  static const _kept = 'hello', _keptAt = 'helloAt';

  /// the last `hello` (JSON) and when it came (ms)
  Future<(Map<String, Object?>, int)?> kept() async {
    final raw = await _read(_kept);
    if (raw == null) return null;
    return (jsonDecode(raw) as Map<String, Object?>, int.tryParse(await _read(_keptAt) ?? '') ?? 0);
  }

  Future<void> setKept(Map<String, Object?> hello, int at) async {
    await _write(_kept, jsonEncode(hello));
    await _write(_keptAt, '$at');
  }

  /// change some fields of the kept `hello` (lists `sync` sent whole)
  Future<void> patchKept(Map<String, Object?> changes) async {
    if (changes.isEmpty) return;
    final raw = await _read(_kept);
    if (raw == null) return;
    await _write(_kept, jsonEncode({...jsonDecode(raw) as Map<String, Object?>, ...changes}));
  }

  /// the account the kept chat belongs to
  Future<String?> owner() => _read(_owner);
  Future<void> setOwner(String uid) => _write(_owner, uid);
}

/// The last answer of a screen's server call, kept on the phone (a group's info, its members, its invite link): the
/// screen shows it at once next time while the fresh answer comes, like WhatsApp. Rows `kept:<what>` of KeyValues
/// (wiped with the rest at sign-out).
class KeptAnswerRepository {
  KeptAnswerRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  Future<String?> read(String key) async => (await (_db.select(_db.keyValues)..where((t) => t.key.equals('kept:$key'))).getSingleOrNull())?.value;

  /// [value] null: forget it
  Future<void> write(String key, String? value) => value == null
      ? (_db.delete(_db.keyValues)..where((t) => t.key.equals('kept:$key'))).go()
      : _db.into(_db.keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: 'kept:$key', value: value));
}

/// What waits in the send queue: a message of mine (text, photo, voice, sticker), a change to a message already
/// sent (react, edit, pin), or a change of my settings (`setting`: payload `call` = chat-prefs · my-teams · chat-folders ·
/// pm-policy · profile, `body` = what to send). (Delete for everyone is not queued: it waits for the server's answer.)
enum OcOutboxKind {
  text,
  photo,
  voice,
  video,
  doc,
  sticker,
  react,
  edit,
  pin,
  vote,
  setting;

  /// a new message (shown with a clock / Retry); else a change, shown at once and undone if refused
  bool get isMessage => index <= sticker.index;
}

class OcQueued {
  const OcQueued({required this.opId, required this.clientId, required this.room, required this.kind, required this.payload, this.file, required this.localJson, required this.failed, required this.attempts, required this.nextAt, this.lastError});

  final String opId, clientId, room;
  final OcOutboxKind kind;
  final Map<String, Object?> payload;
  final Uint8List? file;

  /// a message: the copy shown meanwhile; a change: the message as it was before; a setting: the values before
  /// (all three: to undo a refusal)
  final Map<String, Object?> localJson;
  ApiMessage get local => ApiMessage.fromJson(localJson);

  /// a setting: which call (chat-prefs, my-teams, chat-folders, pm-policy, profile) and its body
  String? get call => payload['call'] as String?;
  Map<String, Object?> get body => (payload['body'] as Map?)?.cast<String, Object?>() ?? const {};

  /// refused by the server (Retry / Discard); else waiting or on its way
  final bool failed;
  final int attempts, nextAt;
  final String? lastError;

  /// the same, with [add] in its payload
  OcQueued having(Map<String, Object?> add) => OcQueued(opId: opId, clientId: clientId, room: room, kind: kind, payload: {...payload, ...add}, file: file, localJson: localJson, failed: failed, attempts: attempts, nextAt: nextAt, lastError: lastError);

  String? get text => payload['text'] as String?;
  String? get replyTo => payload['replyTo'] as String?;

  static OcQueued fromRow(OcOutboxRow r) => OcQueued(
        opId: r.opId,
        clientId: r.clientId,
        room: r.room,
        kind: OcOutboxKind.values.firstWhere((k) => k.name == r.kind, orElse: () => OcOutboxKind.text),
        payload: jsonDecode(r.payload) as Map<String, Object?>,
        file: r.file,
        localJson: jsonDecode(r.local) as Map<String, Object?>,
        failed: r.state == 'failed',
        attempts: r.attempts,
        nextAt: r.nextAt,
        lastError: r.lastError,
      );
}

/// The send queue (one row per message of mine not yet on the server), oldest first.
class OutboxRepository {
  OutboxRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  /// [local]: the message (shown, or before a change); [before]: a setting's values before
  Future<void> add({required String opId, required String clientId, required String room, required OcOutboxKind kind, required Map<String, Object?> payload, Uint8List? file, ApiMessage? local, Map<String, Object?>? before}) =>
      _db.into(_db.outbox).insert(OutboxCompanion.insert(
            opId: opId,
            clientId: clientId,
            room: room,
            kind: kind.name,
            payload: jsonEncode(payload),
            file: Value(file),
            local: jsonEncode(local?.toJson() ?? before ?? const {}),
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ));

  Future<List<OcQueued>> all() async => [for (final r in await (_db.select(_db.outbox)..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get()) OcQueued.fromRow(r)];

  /// waiting ones whose time has come
  Future<List<OcQueued>> due(int now) async => [
        for (final r in await (_db.select(_db.outbox)
              ..where((t) => t.state.equals('pending') & t.nextAt.isSmallerOrEqualValue(now))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get())
          OcQueued.fromRow(r),
      ];

  Future<OcQueued?> byClientId(String clientId) async {
    final r = await (_db.select(_db.outbox)..where((t) => t.clientId.equals(clientId))).getSingleOrNull();
    return r == null ? null : OcQueued.fromRow(r);
  }

  /// when the next waiting one is due (null: none waiting)
  Future<int?> nextDue() async {
    final q = _db.selectOnly(_db.outbox)
      ..addColumns([_db.outbox.nextAt.min()])
      ..where(_db.outbox.state.equals('pending'));
    return (await q.getSingle()).read(_db.outbox.nextAt.min());
  }

  /// not sent this time: wait until [nextAt], or [failed] (refused)
  Future<void> missed(String opId, {required bool failed, required int nextAt, String? error}) => _db.customUpdate(
        'UPDATE outbox SET state = ?, attempts = attempts + 1, next_at = ?, last_error = ? WHERE op_id = ?',
        variables: [Variable.withString(failed ? 'failed' : 'pending'), Variable.withInt(nextAt), Variable(error), Variable.withString(opId)],
        updates: {_db.outbox},
      );

  /// try a refused one again (now)
  Future<void> again(String clientId) => (_db.update(_db.outbox)..where((t) => t.clientId.equals(clientId))).write(const OutboxCompanion(state: Value('pending'), nextAt: Value(0)));

  /// settings still waiting for [call] (a newer whole value replaces them)
  Future<List<OcQueued>> settings(String call) async => [for (final q in await all()) if (q.kind == OcOutboxKind.setting && q.call == call && !q.failed) q];

  Future<void> remove(String clientId) => (_db.delete(_db.outbox)..where((t) => t.clientId.equals(clientId))).go();

  /// add to what is kept for a queued item (e.g. its sealed form, made once: a retry sends the same bytes)
  Future<void> patch(String opId, Map<String, Object?> add) => _db.transaction(() async {
        final r = await (_db.select(_db.outbox)..where((t) => t.opId.equals(opId))).getSingleOrNull();
        if (r == null) return;
        final p = {...jsonDecode(r.payload) as Map<String, Object?>, ...add};
        await (_db.update(_db.outbox)..where((t) => t.opId.equals(opId))).write(OutboxCompanion(payload: Value(jsonEncode(p))));
      });
}

/// End-to-end encryption on this phone: keys, sessions, sender keys (E2eeStore), and sealed messages opened
/// (E2eePlain). Only E2eeService and its Signal stores use it.
class E2eeRepository {
  E2eeRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  Future<Uint8List?> get(String kind, String id) async =>
      (await (_db.select(_db.e2eeStore)..where((t) => t.kind.equals(kind) & t.id.equals(id))).getSingleOrNull())?.value;

  Future<void> put(String kind, String id, List<int> value) =>
      _db.into(_db.e2eeStore).insertOnConflictUpdate(E2eeStoreCompanion.insert(kind: kind, id: id, value: Uint8List.fromList(value)));

  Future<void> remove(String kind, String id) => (_db.delete(_db.e2eeStore)..where((t) => t.kind.equals(kind) & t.id.equals(id))).go();

  /// every row of [kind] (whose id starts with [prefix])
  Future<Map<String, Uint8List>> all(String kind, {String prefix = ''}) async => {
        for (final r in await (_db.select(_db.e2eeStore)..where((t) => t.kind.equals(kind) & t.id.like('${_escape(prefix)}%', escapeChar: r'\'))).get()) r.id: r.value,
      };

  Future<void> removeAll(String kind, {String prefix = ''}) =>
      (_db.delete(_db.e2eeStore)..where((t) => t.kind.equals(kind) & t.id.like('${_escape(prefix)}%', escapeChar: r'\'))).go();

  static String _escape(String s) => s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  // small values
  Future<String?> text(String id) async {
    final v = await get('meta', id);
    return v == null ? null : utf8.decode(v);
  }

  Future<void> setText(String id, String value) => put('meta', id, utf8.encode(value));

  // ---- sealed messages, opened ----
  Future<List<OcPlainRow>> plains() => _db.select(_db.e2eePlain).get();

  Future<void> putPlain({required String key, required String id, required bool ok, required String json}) => _db.into(_db.e2eePlain).insertOnConflictUpdate(
      E2eePlainCompanion.insert(key: key, id: id, state: ok ? 'ok' : 'bad', json: json, at: DateTime.now().millisecondsSinceEpoch));
}

/// A sealed message opened on this phone, as a backup carries it.
typedef OcPlainCopy = ({String key, String id, String json, int at});

/// A message deleted for me, as a backup carries it.
typedef OcHiddenCopy = ({String id, String room, int at});

/// What only this phone has (BackupService): sealed messages opened, messages deleted for me; and the backup's own
/// state (the row `backup` of KeyValues: wiped at sign-out and gone with the chat file, so a phone that lost its
/// chats never replaces a good backup by itself).
class BackupRepository {
  BackupRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  static const _state = 'backup';

  /// What the sealed messages say, to back up: not those whose time has come; one that will disappear carries when
  /// (`exp`), and a view-once photo goes without its key: a backup can't open it again.
  Future<List<OcPlainCopy>> plains() async {
    final rows = await _db.customSelect(
      r"SELECT p.key, p.id, p.json, p.at, json_extract(m.json, '$.exp') AS exp FROM e2ee_plain p LEFT JOIN messages m ON m.id = p.id WHERE p.state = 'ok'",
    ).get();
    final out = <OcPlainCopy>[];
    for (final r in rows) {
      var json = r.read<String>('json');
      final exp = r.readNullable<int>('exp');
      if (exp != null || json.contains('"once"') || json.contains('"exp"')) {
        final j = jsonDecode(json) as Map<String, Object?>;
        final at = exp ?? (j['exp'] as num?)?.toInt();
        if (at != null && at <= ocNow()) continue;
        json = jsonEncode({...(j['once'] == null ? j : OcEnvelope.fromJson(j).kept.toJson()), 'exp': ?at});
      }
      out.add((key: r.read<String>('key'), id: r.read<String>('id'), json: json, at: r.read<int>('at')));
    }
    return out;
  }

  Future<List<OcHiddenCopy>> hidden() async => [for (final r in await _db.select(_db.hiddenMessages).get()) (id: r.id, room: r.room, at: r.at)];

  /// is there an opened sealed message here (something the server can't give back)?
  Future<bool> hasPlains() async => (await (_db.select(_db.e2eePlain)..where((t) => t.state.equals('ok'))..limit(1)).get()).isNotEmpty;

  /// Add what a backup holds, all or nothing: a message this phone couldn't open is opened now. Those that disappeared
  /// since the backup stay out, and a view-once photo this phone can still open keeps its key.
  Future<void> put(List<OcPlainCopy> all, List<OcHiddenCopy> hidden) => _db.transaction(() async {
        final here = {for (final r in await (_db.select(_db.e2eePlain)..where((t) => t.state.equals('ok'))).get()) r.key};
        final plains = [
          for (final p in all)
            if (!p.json.contains('"once"') || !here.contains(p.key))
              if ((p.json.contains('"exp"') ? (jsonDecode(p.json) as Map)['exp'] : null) case final Object? exp when exp is! num || exp > ocNow()) p,
        ];
        await _db.batch((b) {
          b
            ..insertAllOnConflictUpdate(_db.e2eePlain, [for (final p in plains) E2eePlainCompanion.insert(key: p.key, id: p.id, state: 'ok', json: p.json, at: p.at)])
            ..insertAllOnConflictUpdate(_db.hiddenMessages, [for (final h in hidden) HiddenMessagesCompanion.insert(id: h.id, room: h.room, at: h.at)]);
          for (var i = 0; i < hidden.length; i += 500) {
            final ids = [for (final h in hidden.skip(i).take(500)) h.id];
            b.deleteWhere(_db.messages, (t) => t.id.isIn(ids));
          }
        });
      });

  Future<Map<String, Object?>?> state() async {
    final raw = (await (_db.select(_db.keyValues)..where((t) => t.key.equals(_state))).getSingleOrNull())?.value;
    return raw == null ? null : jsonDecode(raw) as Map<String, Object?>;
  }

  /// null: forget it
  Future<void> setState(Map<String, Object?>? value) => value == null
      ? (_db.delete(_db.keyValues)..where((t) => t.key.equals(_state))).go()
      : _db.into(_db.keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: _state, value: jsonEncode(value)));
}
