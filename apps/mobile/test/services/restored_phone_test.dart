import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/app_lock_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/db/oc_late_database.dart';
import 'package:talkbie/services/device_service.dart';
import 'package:talkbie/services/oc_secrets.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/services/storage_service.dart';

import '../helpers/oc_test_services.dart';

/// The secrets of the phone, which may not open: for ever (a restored backup) or for now (locked, busy).
class _Vault implements FlutterSecureStorage {
  _Vault(this.values);
  final Map<String, String> values;

  /// what reading one of these throws
  final errors = <String, Object>{};

  /// a locked iPhone: says "none"
  bool locked = false;
  final reads = <String>[], deleted = <String>[], written = <String>[];

  @override
  dynamic noSuchMethod(Invocation i) {
    final key = i.namedArguments[#key] as String;
    switch (i.memberName) {
      case #read:
        reads.add(key);
        final e = errors[key];
        return e != null && values.containsKey(key) ? Future<String?>.error(e) : Future<String?>.value(locked ? null : values[key]);
      case #containsKey:
        return Future<bool>.value(values.containsKey(key));
      case #delete:
        deleted.add(key);
        values.remove(key);
        return Future<void>.value();
      case #write:
        written.add(key);
        values[key] = i.namedArguments[#value] as String;
        errors.remove(key);
        return Future<void>.value();
    }
    return super.noSuchMethod(i);
  }
}

// as the plugin gives them (seen on an Android emulator after a restore)
PlatformException _android(String first) => PlatformException(code: 'Exception encountered', message: 'read', details: '$first\n\tat javax.crypto.Cipher.doFinal(Cipher.java:2074)');
final _lost = _android('javax.crypto.BadPaddingException: error:1e000065:Cipher functions:OPENSSL_internal:BAD_DECRYPT');
final _busy = _android("java.lang.NullPointerException: Attempt to invoke interface method 'byte[] StorageCipher.decrypt(byte[])' on a null object reference");

const _all = [OcStorageKeys.token, OcStorageKeys.tokenExp, OcStorageKeys.name, OcStorageKeys.device, OcStorageKeys.deviceKey, OcStorageKeys.deviceKeyOnServer, OcStorageKeys.appLock];
Map<String, String> _secrets() => {
      for (final k in _all) k: 'x',
      OcStorageKeys.tokenExp: '${DateTime.now().add(const Duration(days: 9)).millisecondsSinceEpoch ~/ 1000}',
      OcStorageKeys.name: 'Ana',
      OcStorageKeys.appLock: '0',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => OcSecrets.waits = const [Duration.zero, Duration.zero]);

  group('a secret', () {
    test('never kept: none, asked once', () async {
      final v = _Vault({});
      expect(await OcSecrets.read('a', storage: v), isNull);
      expect(v.reads, hasLength(1));
      expect(v.deleted, isEmpty);
    });

    test('that can never be opened again: none, deleted, tried once', () async {
      for (final e in [_lost, _android('javax.crypto.AEADBadTagException'), _android('java.lang.IllegalArgumentException: bad base-64'), PlatformException(code: 'Unexpected security result code', details: -26275)]) {
        final v = _Vault({'a': '1'})..errors['a'] = e;
        expect(await OcSecrets.read('a', storage: v), isNull);
        expect(v.reads, hasLength(1), reason: '$e');
        expect(v.deleted, ['a']);
      }
    });

    test('opened with a wrong key into rubbish: none, deleted', () async {
      final v = _Vault({'a': 'k\uFFFD\u0003'});
      expect(await OcSecrets.read('a', storage: v), isNull);
      expect(v.deleted, ['a']);
    });

    test('that can\'t be read now: said so after a few tries, never deleted', () async {
      for (final e in [_busy, _android('java.io.IOException: read failed'), PlatformException(code: 'Unexpected security result code', details: -25308)]) {
        final v = _Vault({'a': '1'})..errors['a'] = e;
        await expectLater(OcSecrets.read('a', storage: v), throwsA(isA<OcSecretsBusy>()));
        expect(v.reads, hasLength(3), reason: '$e');
        expect(v.deleted, isEmpty);
        v.errors.clear();
        expect(await OcSecrets.read('a', storage: v), '1');
      }
    });

    test('a locked iPhone that says "none" for one it has is not believed', () async {
      final v = _Vault({'a': '1'})..locked = true;
      await expectLater(OcSecrets.read('a', storage: v), throwsA(isA<OcSecretsBusy>()));
      expect(v.deleted, isEmpty);
    });
  });

  group('the app starts', () {
    Future<({FakeNavigation nav, _Vault vault})> phone(Object error) async {
      final s = await setUpServices();
      final v = _Vault(_secrets());
      for (final k in _all) {
        v.errors[k] = error;
      }
      final storage = StorageService(secure: v);
      await storage.init();
      locator
        ..unregister<StorageService>()
        ..registerSingleton<StorageService>(storage);
      return (nav: s.nav, vault: v);
    }

    test('after a restore: signed out, on the welcome page, and a new sign-in has all it needs', () async {
      final (nav: nav, vault: v) = await phone(_lost);
      await locator<AppLockService>().restore();
      await locator<StartService>().start();
      expect(nav.log.last, contains('welcome'));
      expect(locator<SessionService>().signedIn, isFalse);
      expect(locator<AppLockService>().on, isFalse);
      for (final k in [OcStorageKeys.token, OcStorageKeys.tokenExp, OcStorageKeys.name, OcStorageKeys.appLock]) {
        expect(v.values, isNot(contains(k)));
        expect(v.reads.where((x) => x == k), hasLength(1), reason: '$k: tried once');
      }
      final me = await locator<DeviceService>().describe();   // (what asking for a code sends)
      expect(me.id, isNot('x'));
      expect(me.key, isNotEmpty);
    });

    test('while the secrets can\'t be read: not signed out, a page with Try again; then it opens, locked', () async {
      final (nav: nav, vault: v) = await phone(_busy);
      await locator<AppLockService>().restore();
      await locator<StartService>().start();
      expect(nav.log.last, contains('unavailable'));
      expect(v.deleted, isEmpty);
      expect(v.written, isEmpty);

      v.errors.clear();
      await locator<StartService>().start();
      expect(nav.log.last, isNot(contains('unavailable')));
      expect(nav.log.last, isNot(contains('welcome')));
      expect(locator<SessionService>().token, 'x');
      expect(locator<AppLockService>().visible, isTrue);
    });
  });

  group('the chat file', () {
    late Directory dir;
    late File file;
    final key = 'a' * 64;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('oc-chatfile');
      file = File('${dir.path}/chat.sqlite');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    void fill() => sqlite.sqlite3.open(file.path)
      ..execute('CREATE TABLE t (a)')
      ..execute('INSERT INTO t VALUES (1)')
      ..dispose();

    test('of another install: it goes, with its parts', () {
      file.writeAsBytesSync(List.generate(8192, (i) => (i * 37 + 11) % 256));
      File('${file.path}-wal').writeAsStringSync('x');
      ocReadyFile(file, key);
      expect(dir.listSync(), isEmpty);
    });

    test('that is good stays', () {
      fill();
      ocReadyFile(file, key);
      expect(file.existsSync(), isTrue);
    });

    test('that can\'t be opened now (in use, not allowed) stays as it is', () {
      fill();
      final other = sqlite.sqlite3.open(file.path)..execute('BEGIN EXCLUSIVE');
      expect(() => ocReadyFile(file, key), throwsA(isA<sqlite.SqliteException>()));
      other
        ..execute('ROLLBACK')
        ..dispose();
      Process.runSync('chmod', ['000', file.path]);
      expect(() => ocReadyFile(file, key), throwsA(isA<sqlite.SqliteException>()));
      Process.runSync('chmod', ['600', file.path]);
      final db = sqlite.sqlite3.open(file.path);
      expect(db.select('SELECT a FROM t').single['a'], 1);
      db.dispose();
    });

    test('a database that couldn\'t be opened is tried again by the next one who asks, and opened once', () async {
      var asked = 0;
      final db = OcDatabase(OcLateDatabase(() async {
        if (asked++ == 0) throw const OcSecretsBusy('k', 'locked');
        return NativeDatabase.memory() as QueryExecutor;
      }));
      addTearDown(db.close);
      await expectLater(db.customSelect('SELECT 1 AS a').get(), throwsA(isA<OcSecretsBusy>()));
      final both = await Future.wait([db.customSelect('SELECT 1 AS a').get(), db.customSelect('SELECT 2 AS a').get()]);
      expect([for (final r in both) r.single.data['a']], [1, 2]);
      await db.transaction(() async => db.customStatement('CREATE TABLE z (a)'));
      expect(asked, 2);
    });
  });
}
