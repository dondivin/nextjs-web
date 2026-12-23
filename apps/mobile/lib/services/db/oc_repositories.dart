import 'dart:convert';

import 'package:drift/drift.dart';

import '../../app/app.locator.dart';
import '../api/generated/api_models.g.dart';
import 'oc_database.dart';

/// The repositories: the only code that reads or writes the chat kept on the phone. Services use them; screens never
/// do (they read ChatService). Each one works inside a caller's transaction too (`OcDatabase.transaction`).

/// Messages from the server, by the server's room id.
class MessageRepository {
  MessageRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  /// add or replace; a deleted one is removed
  Future<void> put(Iterable<ApiMessage> list) async {
    final keep = <ApiMessage>[], gone = <String>[];
    for (final m in list) {
      if (m.id.startsWith('local-')) continue;   // (mine on its way: in the send queue)
      if (m.deleted == true) {
        gone.add(m.id);
      } else {
        keep.add(m);
      }
    }
    if (keep.isEmpty && gone.isEmpty) return;
    await _db.batch((b) {
      for (final m in keep) {
        final up = m.up;
        final row = MessagesCompanion.insert(id: m.id, room: m.room, ts: m.ts, up: Value(up ?? 0), json: jsonEncode(m.toJson()));
        // same id: replaced only by a copy at least as new (a copy without a stamp always: it can't be compared)
        b.insert(_db.messages, row, onConflict: DoUpdate<$MessagesTable, OcMessageRow>((_) => row, where: (old) => up == null ? const Constant(true) : old.up.isSmallerOrEqualValue(up)));
      }
      if (gone.isNotEmpty) b.deleteWhere(_db.messages, (t) => t.id.isIn(gone));
    });
    _db.messageChanges.add({for (final m in list) if (!m.id.startsWith('local-')) m.room});
  }

  Future<void> remove(Iterable<String> ids) async {
    final list = ids.toList();
    if (list.isEmpty) return;
    final rooms = {for (final r in await (_db.selectOnly(_db.messages)..addColumns([_db.messages.room])..where(_db.messages.id.isIn(list))).get()) r.read(_db.messages.room)!};
    await (_db.delete(_db.messages)..where((t) => t.id.isIn(list))).go();
    if (rooms.isNotEmpty) _db.messageChanges.add(rooms);
  }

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
      return ApiMessage.fromJson(jsonDecode(json) as Map<String, Object?>);
    } catch (_) {
      return null;   // (written by an older version of the app: skipped)
    }
  }
}

/// Messages deleted "for me" (this phone only).
class HiddenRepository {
  HiddenRepository([OcDatabase? db]) : _db = db ?? locator<OcDatabase>();
  final OcDatabase _db;

  /// hide it here and drop the kept copy, in one write
  Future<void> hide(String id, String room) => _db.transaction(() async {
        await _db.into(_db.hiddenMessages).insertOnConflictUpdate(HiddenMessagesCompanion.insert(id: id, room: room, at: DateTime.now().millisecondsSinceEpoch));
        await (_db.delete(_db.messages)..where((t) => t.id.equals(id))).go();
      });

  Future<Set<String>> ids() async => {for (final r in await _db.select(_db.hiddenMessages).get()) r.id};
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
/// sent (react, edit), or a change of my settings (`setting`: payload `call` = chat-prefs · my-teams · chat-folders ·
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
