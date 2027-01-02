import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../../constants/oc_storage_keys.dart';
import '../oc_no_backup.dart';
import '../oc_secrets.dart';
import 'oc_late_database.dart';

part 'oc_database.g.dart';

/// [ids]: messages gone from this phone; [files]: the digests of the attachments the sealed ones had (their file names).
typedef OcErased = ({Set<String> ids, Set<String> files});

/// Messages from the server, as it sent them (JSON of ApiMessage), by the server's room id (`lounge`, a match id,
/// `g:<id>`, `pm:<a>_<b>`, `dm:<uid>`): the app's id needs who is signed in (OcRoomIds.app).
@DataClassName('OcMessageRow')
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get room => text()();
  IntColumn get ts => integer()();

  /// the server's last change of it (`up`, ms; 0 = unknown): an older copy never replaces a newer one
  IntColumn get up => integer().withDefault(const Constant(0))();
  TextColumn get json => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Messages I deleted "for me": on this phone only (the server and the others keep them). Never shown again.
@DataClassName('OcHiddenRow')
class HiddenMessages extends Table {
  TextColumn get id => text()();
  TextColumn get room => text()();
  IntColumn get at => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The send queue: a message (or other change) of mine not yet on the server. [opId] is sent with every try, so the
/// server does it once (a replay answers the first result). [local] is the message shown meanwhile (JSON),
/// [file] the photo or recording (kept here, so it survives a restart).
@DataClassName('OcOutboxRow')
class Outbox extends Table {
  TextColumn get opId => text()();
  TextColumn get clientId => text().unique()();

  /// the app's room id (`pm:<other>`, `g:<id>`, `support`, `sup:<member>`, `lounge`, a match)
  TextColumn get room => text()();

  /// text · photo · voice · sticker
  TextColumn get kind => text()();

  /// what to send (JSON): text, replyTo, batch, sticker, w, h, seconds, peaks, filename, contentType
  TextColumn get payload => text()();
  BlobColumn get file => blob().nullable()();
  TextColumn get local => text()();

  /// pending (waiting or on its way) · failed (refused: Retry or Discard)
  TextColumn get state => text().withDefault(const Constant('pending'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();

  /// not before (ms); 0 = now
  IntColumn get nextAt => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {opId};
}

/// People, as the server sent them (JSON of ApiProfile).
@DataClassName('OcProfileRow')
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get json => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The messages I saved (I5), as they read: [json] is OcSaved. By account ([uid]): they stay when I sign out, and another account here
/// doesn't see them.
@DataClassName('OcSavedRow')
class SavedMessages extends Table {
  TextColumn get uid => text()();
  TextColumn get id => text()();
  IntColumn get at => integer()();
  TextColumn get json => text()();

  @override
  Set<Column> get primaryKey => {uid, id};
}

/// Small values: the sync position (`cursor`), whose data this is (`owner`).
@DataClassName('OcValueRow')
class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// End-to-end encryption, on this phone only (never sent): my identity and pre-keys, the sessions and sender keys,
/// the identities of the people I write to, and small values. [kind] says which: identity · prekey · signed ·
/// session · remote · sender · sent (my sender key given to someone in a group) · changed (a security code changed)
/// · verified · meta. The private keys never leave this table (the whole file is encrypted: OcDatabase).
@DataClassName('OcE2eeRow')
class E2eeStore extends Table {
  TextColumn get kind => text()();
  TextColumn get id => text()();
  BlobColumn get value => blob()();

  @override
  Set<Column> get primaryKey => {kind, id};
}

/// Sealed messages, opened: what each one says (the envelope, JSON), by message id and the sealed bytes' digest
/// ([key] = `<id>:<digest>`), so an edit (new sealed bytes) is opened again and a copy already opened never is (a
/// Signal message opens only once). [state]: ok · bad (this phone can't open it).
@DataClassName('OcPlainRow')
class E2eePlain extends Table {
  TextColumn get key => text()();
  TextColumn get id => text()();
  TextColumn get state => text()();
  TextColumn get json => text()();
  IntColumn get at => integer()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Voice messages this phone wrote down, by message id (VoiceTextService). They go with their message.
@DataClassName('OcVoiceTextRow')
class VoiceTexts extends Table {
  TextColumn get id => text()();
  TextColumn get lang => text()();
  TextColumn get words => text()();

  /// shown under the voice message
  BoolColumn get open => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Messages in another language, by message id (TranslateService). They go with their message.
@DataClassName('OcTranslationRow')
class MessageTranslations extends Table {
  TextColumn get id => text()();

  /// what the message said when it was translated
  TextColumn get source => text()();
  TextColumn get words => text()();
  TextColumn get lang => text()();

  /// the name of the language it was in
  TextColumn get wasIn => text()();

  /// by Google Translate
  BoolColumn get google => boolean()();

  /// shown in place of the message
  BoolColumn get open => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// The chat kept on the phone (sqlite): what the server sent, the send queue and the sync position. Only the
/// repositories (lib/services/db/) read and write it. Tests open it in memory: `OcDatabase(NativeDatabase.memory())`.
@DriftDatabase(tables: [Messages, Outbox, Profiles, KeyValues, HiddenMessages, E2eeStore, E2eePlain, VoiceTexts, MessageTranslations, SavedMessages])
class OcDatabase extends _$OcDatabase {
  OcDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  /// The rooms (server ids) whose stored messages just changed: the chat on screen is read again from here, so what
  /// shows is always what the phone keeps (MessageRepository writes, ChatService listens).
  final messageChanges = StreamController<Set<String>>.broadcast(sync: true);

  /// Messages gone for good (their time came, or deleted for everyone): E2eeService forgets what they said and deletes
  /// their files; ChatService takes them off the screen.
  final erased = StreamController<OcErased>.broadcast(sync: true);

  /// a message that will disappear was stored: when (ms). ExpiryService wakes up then.
  final expiring = StreamController<int>.broadcast(sync: true);

  /// Raise it with every change of the tables, and add the step to [migration].
  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement('CREATE INDEX IF NOT EXISTS messages_room_ts ON messages (room, ts)');
          await customStatement('CREATE INDEX IF NOT EXISTS e2ee_plain_id ON e2ee_plain (id)');
        },
        onUpgrade: (m, from, to) async {
          // 2: messages' change stamp (newest copy wins), messages deleted for me
          if (from < 2) {
            await m.addColumn(messages, messages.up);
            await m.createTable(hiddenMessages);
          }
          // 3: end-to-end encryption (keys, sessions; sealed messages opened)
          if (from < 3) {
            await m.createTable(e2eeStore);
            await m.createTable(e2eePlain);
            await customStatement('CREATE INDEX IF NOT EXISTS e2ee_plain_id ON e2ee_plain (id)');
          }
          // 4: voice messages written down
          if (from < 4) await m.createTable(voiceTexts);
          // 5: messages in another language
          if (from < 5) await m.createTable(messageTranslations);
          // 6: saved messages (they were in the preferences: SavedService brings them)
          if (from < 6) await m.createTable(savedMessages);
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          // (what is deleted is overwritten in the file, not only unlinked)
          await customStatement('PRAGMA secure_delete = ON');
        },
      );

  /// Empty every table (signed out, or another account's data). [all] false: only what the server sent (its
  /// `reset`), keeping the send queue and whose data it is. Saved messages always stay ([savedMessages]).
  Future<void> wipe({bool all = true}) => transaction(() async {
        await delete(messages).go();
        await delete(voiceTexts).go();
        await delete(messageTranslations).go();
        await delete(profiles).go();
        if (all) {
          await delete(hiddenMessages).go();
          await delete(keyValues).go();
          await delete(outbox).go();
          // (the keys belong to the account on this phone: a new sign-in makes new ones)
          await delete(e2eeStore).go();
          await delete(e2eePlain).go();
        }
      });
}

/// The chat file, encrypted with SQLCipher (owner's decision: decrypted messages are kept here). Its key is 32 random
/// bytes made once and kept in the keychain (OcStorageKeys.dbKey); it never leaves the phone.
///
/// - Android: SQLCipher replaces SQLite in **both** isolates (the database runs in a background one: `isolateSetup`).
/// - A file from an older build (plain) is encrypted once (`sqlcipher_export`). A file that opens neither way (the
///   key was lost, or it is damaged) is deleted: everything in it comes back from the server (`hello`, `sync`);
///   only messages still waiting to be sent are lost.
/// - The key or the file can't be had **now** (the phone is locked, its disk is full, the file is in use): nothing is made or
///   deleted, what asked fails, and the next one tries again (OcLateDatabase).
/// - No SQLCipher in this build: nothing is written to disk (a database in memory), never a plain file.
QueryExecutor _open() => OcLateDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      final file = ocChatFile(dir);
      if (Platform.isAndroid) await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions();
      _useCipher();
      if (!_cipherAvailable()) {
        debugPrint('[OcDatabase] SQLCipher missing: the chat is kept in memory only');
        return NativeDatabase.memory();
      }
      final key = await _dbKey();
      ocReadyFile(file, key);
      return NativeDatabase.createInBackground(file, isolateSetup: _useCipher, setup: (db) => db.execute(_keyPragma(key)));
    });

/// The chat file in [dir]. An app up to 1.0.3 named it otherwise: moved once, the file itself last, so a move that was
/// cut short goes on at the next start. If it can't be moved, it is used where it is: no chat is lost for a name.
@visibleForTesting
File ocChatFile(Directory dir) {
  final file = File('${dir.path}/${OcNoBackup.database}'), old = File('${dir.path}/oddsclub-chat.sqlite');
  if (file.existsSync() || !old.existsSync()) return file;
  void move(File from, File to) {
    for (final part in ['-wal', '-shm', '-journal', '']) {
      final f = File('${from.path}$part');
      if (f.existsSync()) f.renameSync('${to.path}$part');
    }
  }

  try {
    move(old, file);
    return file;
  } catch (e) {
    debugPrint('[OcDatabase] the chat file keeps its old name: $e');
    try {
      move(file, old);   // (its parts belong together: the last messages may be in `-wal`)
    } catch (_) {}
    return old;
  }
}

/// Make sure [file] opens with [key], or is gone. Throws, and touches nothing, when that can't be known now.
@visibleForTesting
void ocReadyFile(File file, String key) {
  if (!file.existsSync() || _opens(file, key: key)) return;
  if (_opens(file) && _encryptPlain(file, key)) return;
  debugPrint('[OcDatabase] the chat file can\'t be opened: starting again from the server');
  _deleteFiles(file);
}

/// Is it what the file holds (another key, or damaged), not something that passes (in use, disk full, not allowed now)?
bool _unreadable(Object e) => e is sqlite.SqliteException && const {sqlite.SqlError.SQLITE_NOTADB, sqlite.SqlError.SQLITE_CORRUPT}.contains(e.resultCode);

/// SQLCipher instead of SQLite (in each isolate that opens a database)
void _useCipher() {
  if (Platform.isAndroid) open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
}

String _keyPragma(String keyHex) => 'PRAGMA key = "x\'$keyHex\'"';

bool _cipherAvailable() {
  try {
    final db = sqlite.sqlite3.openInMemory();
    try {
      final r = db.select('PRAGMA cipher_version');
      return r.isNotEmpty && '${r.first.values.first ?? ''}'.isNotEmpty;
    } finally {
      db.dispose();
    }
  } catch (_) {
    return false;
  }
}

Future<String> _dbKey() async {
  const storage = FlutterSecureStorage();
  final have = await OcSecrets.read(OcStorageKeys.dbKey);   // (throws when it can't be read now: no new key then)
  if (have != null && RegExp(r'^[0-9a-f]{64}$').hasMatch(have)) return have;
  final r = Random.secure();
  final key = List<int>.generate(32, (_) => r.nextInt(256)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  await storage.write(key: OcStorageKeys.dbKey, value: key);
  return key;
}

/// does [file] open (with [key], or plain when null)? Throws when that can't be known now.
bool _opens(File file, {String? key}) {
  sqlite.Database? db;
  try {
    db = sqlite.sqlite3.open(file.path);
    if (key != null) db.execute(_keyPragma(key));
    db.select('SELECT count(*) FROM sqlite_master');
    return true;
  } catch (e) {
    if (!_unreadable(e)) rethrow;
    return false;
  } finally {
    db?.dispose();
  }
}

/// a plain file of an older build, encrypted in place (true: done; false: it is damaged). Throws, and keeps it, when it can't be done now.
bool _encryptPlain(File file, String key) {
  final enc = File('${file.path}.enc');
  if (enc.existsSync()) enc.deleteSync();
  try {
    final db = sqlite.sqlite3.open(file.path);
    try {
      db.execute("ATTACH DATABASE '${enc.path.replaceAll("'", "''")}' AS enc KEY \"x'$key'\"");
      db.execute("SELECT sqlcipher_export('enc')");
      final v = db.select('PRAGMA user_version').first.values.first;
      db.execute('PRAGMA enc.user_version = $v');   // (keeps the schema version: migrations run as usual)
      db.execute('DETACH DATABASE enc');
    } finally {
      db.dispose();
    }
    if (!_opens(enc, key: key)) throw StateError('copy not readable');
    _deleteFiles(file);
    enc.renameSync(file.path);
    debugPrint('[OcDatabase] the chat file is now encrypted');
    return true;
  } catch (e) {
    debugPrint('[OcDatabase] the chat file was not encrypted: $e');
    if (enc.existsSync()) enc.deleteSync();
    if (!_unreadable(e)) rethrow;
    return false;
  }
}

void _deleteFiles(File file) {
  for (final f in [file, File('${file.path}-wal'), File('${file.path}-shm'), File('${file.path}-journal')]) {
    if (f.existsSync()) f.deleteSync();
  }
}
