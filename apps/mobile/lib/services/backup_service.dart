import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../models/oc_error.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'backup/oc_backup_file.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'data_service.dart';
import 'db/oc_repositories.dart';
import 'e2ee/oc_sealed.dart';
import 'e2ee_service.dart';
import 'logger_service.dart';
import 'start_service.dart';
import 'sync_service.dart';

/// Chat backup and restore (docs/CHAT-MOBILE-API.md §8.15). The server keeps every message, but it can't read the
/// sealed ones, and a Signal message opens only once, on one phone: what they say exists only here. So the backup
/// holds what the server can't give back: sealed messages opened (with the keys of their photos and files), messages
/// deleted for me, saved messages, what I have read. The messages themselves come from the server as usual, so a
/// restore never brings back one that was deleted or edited since. The phone's own encryption keys are never in it.
///
/// It is encrypted on the phone with a key from a password only the member knows (OcBackupKey, OcBackupFile). That
/// key is kept in the encrypted chat file, for the automatic backups; it goes with it (sign-out, app removed), so a
/// phone that lost its chats never replaces a good backup by itself.
class BackupService with ListenableServiceMixin {
  BackupService() {
    listenToReactiveValues([_version]);
  }

  final _version = ReactiveValue<int>(0);
  final _log = locator<LoggerService>();
  late final _repo = BackupRepository();
  OcApi get _api => locator<ApiService>().api;
  ChatService get _chat => locator<ChatService>();
  String _t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);

  /// automatic backups: once a day; a big one waits for Wi-Fi; after a failed try, not again before an hour
  static const every = Duration(hours: 24), retry = Duration(hours: 1);
  static const bigOne = 2 * 1024 * 1024;

  /// the clock (tests move it)
  DateTime Function() now = DateTime.now;

  Map<String, Object?>? _state;
  ApiBackupInfoResultBackup? _remote;
  DateTime? _tried;
  Future<void>? _running;
  StreamSubscription<OcSyncEvent>? _sub;

  /// this phone backs up (it has the key)
  bool get on => _state != null;
  bool get auto => _state?['auto'] == true;

  /// the last backup this phone made or restored (null: none yet)
  DateTime? get at => switch (_state?['at']) { final int ms => DateTime.fromMillisecondsSinceEpoch(ms), _ => null };
  int get size => (_state?['size'] as int?) ?? 0;
  int get messages => (_state?['messages'] as int?) ?? 0;

  /// a backup is being made now
  bool get working => _running != null;

  /// the account's backup on the server (after [load] or [found]); null: none
  ApiBackupInfoResultBackup? get remote => _remote;

  /// how many messages a backup says it holds
  static int messagesIn(ApiBackupInfoResultBackup b) => (b.meta['messages'] as num?)?.toInt() ?? 0;

  void _changed() => _version.value++;

  // ---- start / stop ----
  /// Signed in: back up by itself from now on, after a sync (the phone is online and up to date then).
  Future<void> attach() async {
    _sub ??= locator<SyncService>().events.listen((e) {
      if (e is OcPulled) unawaited(_byItself());
    });
    await _readState();
  }

  Future<void> _readState() async {
    try {
      _state = await _repo.state();
    } catch (e) {
      _log.warn('backup: state not read', e);
      _state = null;
    }
    _changed();
  }

  /// signed out (the state itself goes with the phone's database)
  void reset() {
    _state = null;
    _remote = null;
    _tried = null;
    _changed();
  }

  /// what this phone and the server have (throws [OcError])
  Future<void> load() async {
    await _readState();
    _remote = (await _api.backupInfo()).backup;
    _changed();
  }

  /// Is there a backup to offer after signing in? Never holds the start for long: no answer = no.
  Future<bool> found() async {
    try {
      _remote = (await _api.backupInfo().timeout(const Duration(seconds: 6))).backup;
      return _remote != null;
    } catch (e) {
      _log.warn('backup: not asked', e);
      return false;
    }
  }

  // ---- making one ----
  /// Turn it on, or change the password: a new key, and a backup with it at once. The key is kept only once the
  /// server has that backup, so a failure leaves everything as it was.
  Future<void> setPassword(String password) async {
    await _running?.catchError((Object _) {});
    final k = await _derive(password);
    await _run(() => _upload(k, auto: _state == null || auto));
  }

  /// back up now (one at a time; throws [OcError])
  Future<void> backUp() {
    final k = _key;
    if (k == null) throw StateError('backup is off');
    return _running ?? _run(() => _upload(k, auto: auto));
  }

  Future<void> _run(Future<void> Function() work) {
    final f = _running = work().whenComplete(() {
      _running = null;
      _changed();
    });
    _changed();
    return f;
  }

  OcBackupKey? get _key => switch (_state) {
        {'key': final String key, 'check': final String check, 'salt': final String salt} => OcBackupKey(key: base64Decode(key), check: check, salt: base64Decode(salt)),
        _ => null,
      };

  Future<void> _upload(OcBackupKey k, {required bool auto}) async {
    final content = await this.content(), uid = content['uid'] as String, messages = (content['plains'] as List).length;
    final file = await seal(content, k.key);
    final r = await _api.backupPut(
      file: OcUpload(bytes: file.data, filename: 'backup.bin', contentType: 'application/octet-stream'),
      keyCheck: k.check,
      sha256: file.sha,
      version: '${OcBackupFile.version}',
      meta: jsonEncode({...k.meta, 'messages': messages, 'app': await StartService.appVersion()}),
    );
    await _keepState(uid, k, auto: auto, at: r.at, size: r.size, messages: messages);
    _remote = null;   // (asked again when a screen needs it)
  }

  /// Everything only this phone has: what goes into a backup, and to a new device of mine (DevicesService).
  Future<Map<String, Object?>> content() async {
    final uid = _chat.uid;
    if (uid == null) throw OcError(status: 0, message: _t('chat.offline'));
    final plains = await _repo.plains(), hidden = await _repo.hidden();
    return {
      'v': OcBackupFile.version,
      'uid': uid,
      'at': now().millisecondsSinceEpoch,
      'plains': [for (final p in plains) [p.key, p.id, p.json, p.at]],
      'hidden': [for (final h in hidden) [h.id, h.room, h.at]],
      'phone': await _chat.phoneOnly(),
    };
  }

  /// only for the account it is about: signed out (or in as another) meanwhile, nothing is kept
  Future<void> _keepState(String uid, OcBackupKey k, {required bool auto, required int at, required int size, required int messages}) async {
    if (_chat.uid != uid || await locator<SyncService>().state.owner() != uid) return;
    final s = <String, Object?>{'key': base64Encode(k.key), 'check': k.check, 'salt': base64Encode(k.salt), 'auto': auto, 'at': at, 'size': size, 'messages': messages};
    await _repo.setState(s);
    _state = s;
    _changed();
  }

  Future<void> setAuto(bool on) async {
    final s = _state;
    if (s == null) return;
    _state = {...s, 'auto': on};
    _changed();
    await _repo.setState(_state);
  }

  Future<void> _byItself() async {
    if (!on || !auto || working) return;
    final t = now(), last = at;
    if (last != null && t.difference(last) < every) return;
    if (_tried != null && t.difference(_tried!) < retry) return;
    if (size > bigOne && !locator<DataService>().onWifi) return;
    _tried = t;
    try {
      await backUp();
      _tried = null;
    } catch (e) {
      _log.warn('backup: not made', e);
    }
  }

  /// Before signing out (which empties this phone): is everything only this phone has in a backup? Backs up first
  /// when it is on. False: signing out now loses private chats.
  /// (A linked device has nothing alone: the main phone has it all.)
  Future<bool> safeToLeave() async {
    if (locator<E2eeService>().linked) return true;
    if (!on) return !await _repo.hasPlains();
    try {
      await backUp();
      return true;
    } catch (e) {
      _log.warn('backup: not made before signing out', e);
      return false;
    }
  }

  /// delete it on the server, and stop backing up
  Future<void> delete() async {
    await _running?.catchError((Object _) {});
    await _api.backupDelete();
    await _repo.setState(null);
    _state = null;
    _remote = null;
    _changed();
  }

  // ---- restoring ----
  /// Open the account's backup with [password] and add what it holds to this phone; how many messages came back.
  /// This phone then backs up with the same password. Throws [OcError] with the reason in words.
  Future<int> restore(String password) async {
    final b = (await _api.backupInfo()).backup;
    _remote = b;
    if (b == null || b.url == null) throw _error('app.backup.err.none');
    if (b.version > OcBackupFile.version) throw _error('app.backup.err.newer');
    final salt = OcBackupKey.saltOf(b.meta);
    if (salt == null) throw _error('app.backup.err.damaged');
    final k = await _derive(password, salt);
    if (k.check != b.keyCheck) throw _error('app.backup.err.password');

    final data = await locator<ApiService>().downloadMine(b.url!, size: b.size);
    final Map<String, Object?> content;
    try {
      content = await open(data, k.key, b.sha256);
    } catch (e) {
      _log.warn('backup: not opened', e);
      throw _error('app.backup.err.damaged');
    }

    final messages = await takeIn(content), uid = content['uid'] as String;
    // (a salt of our own from here on: the one that came with the backup was chosen elsewhere)
    final mine = await _derive(password);
    await _keepState(uid, mine, auto: true, at: b.at, size: b.size, messages: messages);
    return messages;
  }

  /// Add what [content] holds to this phone; how many messages came. Only for the account signed in here.
  Future<int> takeIn(Map<String, Object?> content) async {
    if (content['uid'] != await _account()) throw _error('app.backup.err.damaged');
    final plains = <OcPlainCopy>[
      for (final x in (content['plains'] as List).cast<List<Object?>>()) (key: x[0] as String, id: x[1] as String, json: x[2] as String, at: (x[3] as num).toInt()),
    ];
    final hidden = <OcHiddenCopy>[
      for (final x in (content['hidden'] as List).cast<List<Object?>>()) (id: x[0] as String, room: x[1] as String, at: (x[2] as num).toInt()),
    ];
    await locator<E2eeService>().takeIn(() => _repo.put(plains, hidden));
    await _chat.addPhoneOnly((content['phone'] as Map? ?? const {}).cast<String, Object?>());
    return plains.length;
  }

  // The slow work, away from the screen's thread. Static: an isolate gets only what it is given, never the service.
  static Future<OcBackupKey> _derive(String password, [Uint8List? salt]) => Isolate.run(() => OcBackupKey.derive(password, salt));
  static Future<({Uint8List data, String sha})> seal(Map<String, Object?> content, Uint8List key) => Isolate.run(() => OcBackupFile.seal(content, key));
  static Future<Map<String, Object?>> open(Uint8List data, Uint8List key, String? sha) => Isolate.run(() {
        if (sha != null && OcFileCrypto.sha256Hex(data) != sha) throw const FormatException('changed on the way');
        return OcBackupFile.open(data, key);
      });

  OcError _error(String key) => OcError(status: 422, message: _t(key));

  /// The account's id, once its first `hello` is kept here: before that, the phone's database still changes hands
  /// (SyncService.adoptHello empties it) and would drop what is restored.
  Future<String> _account() async {
    for (var i = 0; i < 100; i++) {
      final uid = _chat.uid;
      if (uid != null && await locator<SyncService>().state.owner() == uid) {
        await _chat.idle();
        return uid;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    throw OcError(status: 0, message: _t('chat.offline'));
  }
}
