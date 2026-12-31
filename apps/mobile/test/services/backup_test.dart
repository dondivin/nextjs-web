// Chat backup and restore (BackupService): what it holds, wrong passwords and damaged files, when it runs by itself,
// and that it never replaces or loses a good backup by accident. The round trip with really sealed messages between
// two phones is in e2ee_test.dart.
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/backup/oc_backup_file.dart';
import 'package:talkbie/services/backup_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/data_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/ui/views/account/account_viewmodel.dart';
import 'package:talkbie/ui/views/backup/backup_viewmodel.dart';
import 'package:talkbie/ui/views/backup_password/backup_password_viewmodel.dart';
import 'package:talkbie/ui/views/restore_backup/restore_backup_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const pw = 'river-stone-42';
String t(String key) => locator<ConfigService>().t(key);
BackupService get backup => locator<BackupService>();
BackupRepository get repo => BackupRepository();

typedef Phone = ({FakeServer server, FakeNavigation nav, FakeLive live});

/// a phone signed in to the account, over [db], with the server's [b]
Future<Phone> phone(FakeBackup b, {OcDatabase? db, bool hello = true}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'}, db: db);
  for (final c in ['receipt', 'presence', 'logout']) {
    s.server.on('/chat-api/$c', (_) => {'ok': true});
  }
  b.serve(s.server);
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  if (hello) {
    s.live.emit(fixture('hello_member.json'));
    await settled();
  }
  await backup.attach();
  return s;
}

OcPlainCopy plain(String id, String text) => (key: '$id:abc', id: id, json: jsonEncode({'v': 1, 'text': text}), at: 5);

Matcher refused(String key) => throwsA(isA<OcError>().having((e) => e.message, 'message', t(key)));

void main() {
  test('the file: opens with its key only, and not when a byte changed', () {
    final k = OcBackupKey.derive(pw), again = OcBackupKey.derive(pw, k.salt), other = OcBackupKey.derive('river-stone-43', k.salt);
    expect(again.key, k.key);
    expect(again.check, k.check);
    expect(other.check, isNot(k.check));
    final f = OcBackupFile.seal({'a': 'é'}, k.key);
    expect(OcBackupFile.open(f.data, k.key), {'a': 'é'});
    expect(() => OcBackupFile.open(f.data, other.key), throwsA(anything));
    final changed = Uint8List.fromList(f.data)..[30] ^= 1;
    expect(() => OcBackupFile.open(changed, k.key), throwsA(anything));
    expect(() => OcBackupFile.open(Uint8List(0), k.key), throwsA(anything));
    expect(OcBackupKey.saltOf(jsonDecode(jsonEncode(k.meta)) as Map<String, Object?>), k.salt);
    expect(OcBackupKey.saltOf({...k.meta, 'n': 2}), isNull);   // (a weaker setting is refused)
  });

  test('holds what only the phone has, comes back on a new phone, and never sends the password', () async {
    final b = FakeBackup();
    final s = await phone(b);
    final chat = locator<ChatService>();
    await repo.put([plain('m1', 'one'), plain('m2', 'two')], [(id: 'gone1', room: 'lounge', at: 9)]);
    final room = chat.rooms.firstWhere((r) => chat.messages(r.id).isNotEmpty);
    final kept = chat.messages(room.id).last;
    await chat.setSaved(room.id, kept, true);
    await chat.setShield(room.id, true);
    await backup.setPassword(pw);
    expect(backup.on, isTrue);
    expect(backup.auto, isTrue);
    expect(backup.messages, 2);
    expect(backup.at, DateTime.fromMillisecondsSinceEpoch(b.at));
    final sent = s.server.calls.firstWhere((c) => c.$1 == '/chat-api/backup-put');
    expect(jsonEncode(sent.$2), isNot(contains(pw)));

    // the new phone could not open m1, and hid another message itself
    await phone(b);
    final hid = chat2.messages(room.id).first.id;
    await locator<OcDatabase>().into(locator<OcDatabase>().e2eePlain).insert(E2eePlainCompanion.insert(key: 'm1:abc', id: 'm1', state: 'bad', json: '{}', at: 1));
    await repo.put(const [], [(id: hid, room: 'lounge', at: 9)]);
    expect(await backup.restore(pw), 2);
    expect({for (final p in await repo.plains()) p.id: (jsonDecode(p.json) as Map)['text']}, {'m1': 'one', 'm2': 'two'});
    expect({for (final h in await repo.hidden()) h.id}, {'gone1', hid});
    expect(chat2.isSaved(kept.id), isTrue);
    expect(chat2.shielded(room.id), isTrue);
    expect(chat2.messages(room.id).any((m) => m.id == hid), isFalse);
    // it goes on backing up with the same password, under a salt of its own
    expect(backup.on, isTrue);
    final salt = (jsonDecode(b.fields['meta'] as String) as Map)['salt'];
    await backup.backUp();
    expect((jsonDecode(b.fields['meta'] as String) as Map)['salt'], isNot(salt));
    await phone(b);
    expect(await backup.restore(pw), 2);
  });

  test('a wrong password downloads nothing; a damaged, foreign or newer backup is refused and changes nothing', () async {
    final b = FakeBackup();
    await phone(b);
    await repo.put([plain('m1', 'one')], const []);
    await backup.setPassword(pw);
    final file = b.file!, fields = b.fields;

    await phone(b);
    await expectLater(backup.restore('something-else'), refused('app.backup.err.password'));
    expect(b.downloads, 0);
    b.file = Uint8List.fromList(file)..[40] ^= 1;
    await expectLater(backup.restore(pw), refused('app.backup.err.damaged'));
    b.fields = {...fields}..remove('sha256');   // (the seal itself refuses it too)
    await expectLater(backup.restore(pw), refused('app.backup.err.damaged'));
    b.file = file;
    b.fields = {...fields, 'version': '2'};
    await expectLater(backup.restore(pw), refused('app.backup.err.newer'));
    final k = OcBackupKey.derive(pw, OcBackupKey.saltOf(jsonDecode(fields['meta'] as String) as Map<String, Object?>)!);
    final foreign = OcBackupFile.seal({'v': 1, 'uid': 'someone', 'plains': [], 'hidden': []}, k.key);
    b.file = foreign.data;
    b.fields = {...fields, 'sha256': foreign.sha};
    await expectLater(backup.restore(pw), refused('app.backup.err.damaged'));
    b.file = null;
    await expectLater(backup.restore(pw), refused('app.backup.err.none'));
    expect(await repo.plains(), isEmpty);
    expect(backup.on, isFalse);
  });

  test('restoring waits for the first hello: the account taking over this phone\'s database can\'t drop it', () async {
    final b = FakeBackup();
    await phone(b);
    await repo.put([plain('m1', 'one')], const []);
    await backup.setPassword(pw);
    final s = await phone(b, hello: false);
    final run = backup.restore(pw);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    s.live.emit(fixture('hello_member.json'));
    expect(await run, 1);
    await settled();
    expect(await repo.plains(), hasLength(1));
  });

  test('a failed upload leaves it as it was: not on, or the old password', () async {
    final b = FakeBackup();
    final s = await phone(b);
    s.server.fail('/chat-api/backup-put', 400, 'no');
    await expectLater(backup.setPassword(pw), throwsA(isA<OcError>()));
    expect(backup.on, isFalse);
    expect(backup.working, isFalse);
    b.serve(s.server);
    await backup.setPassword(pw);
    final check = b.fields['keyCheck'];
    s.server.fail('/chat-api/backup-put', 400, 'no');
    await expectLater(backup.setPassword('another-one-9'), throwsA(isA<OcError>()));
    b.serve(s.server);
    await backup.backUp();
    expect(b.fields['keyCheck'], check);
  });

  test('by itself: after a sync, once a day, a big one on Wi-Fi only, not when switched off', () async {
    final b = FakeBackup();
    final s = await phone(b);
    s.server.on('/chat-api/sync', (_) => {'cursor': 5, 'more': false, 'messages': <Object?>[], 'deleted': <Object?>[]});
    final sync = locator<SyncService>();
    await sync.state.setCursor(5);
    Future<void> synced() async {
      await sync.run();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    await synced();
    expect(b.puts, 0);   // (off)
    await backup.setPassword(pw);
    final start = DateTime.fromMillisecondsSinceEpoch(b.at);
    backup.now = () => start.add(const Duration(hours: 23));
    await synced();
    expect(b.puts, 1);
    backup.now = () => start.add(const Duration(hours: 25));
    await backup.setAuto(false);
    await synced();
    expect(b.puts, 1);
    await backup.setAuto(true);
    // a big one waits
    await repo.setState({...(await repo.state())!, 'size': BackupService.bigOne + 1});
    await backup.attach();
    locator<DataService>().onWifi = false;
    await synced();
    expect(b.puts, 1);
    locator<DataService>().onWifi = true;
    await synced();
    expect(b.puts, 2);
  });

  test('a phone that lost its chats has no key: nothing is backed up over the good one', () async {
    final b = FakeBackup();
    await phone(b);
    await repo.put([plain('m1', 'one')], const []);
    await backup.setPassword(pw);
    await phone(b);   // (a new, empty database)
    expect(backup.on, isFalse);
    await locator<SyncService>().run();
    expect(b.puts, 1);
    // signing out empties it too
    final db = OcDatabase(NativeDatabase.memory());
    await phone(b, db: db);
    await backup.restore(pw);
    await locator<StartService>().signedOut();
    expect(backup.on, isFalse);
    expect(await repo.state(), isNull);
  });

  test('delete: gone on the server, and off here', () async {
    final b = FakeBackup();
    await phone(b);
    await backup.setPassword(pw);
    await backup.delete();
    expect(b.file, isNull);
    expect(backup.on, isFalse);
    expect(await repo.state(), isNull);
  });

  group('screens', () {
    test('the password: 8 characters, twice the same; then a backup at once, and back', () async {
      final b = FakeBackup();
      final s = await phone(b);
      final m = BackupPasswordViewModel();
      expect(m.change, isFalse);
      m.field('password').text = 'short';
      m.field('repeat').text = 'other';
      await m.save();
      expect(m.errors, {'password': t('auth.err.password'), 'repeat': t('app.twoStep.err.repeat')});
      expect(b.puts, 0);
      m.field('password').text = pw;
      m.field('repeat').text = pw;
      await m.save();
      expect(b.puts, 1);
      expect(s.nav.last, startsWith('back'));
      expect(BackupPasswordViewModel().change, isTrue);
    });

    test('restore: a wrong password shows under its field; the right one says how many; then home', () async {
      final b = FakeBackup();
      await phone(b);
      await repo.put([plain('m1', 'one')], const []);
      await backup.setPassword(pw);
      final s = await phone(b);
      final m = RestoreBackupViewModel(start: true);
      m.field('password').text = 'not-this-one';
      await m.restore();
      expect(m.errors['password'], t('app.backup.err.password'));
      expect(m.restored, isNull);
      m.field('password').text = pw;
      await m.restore();
      expect(m.errors, isEmpty);
      expect(m.restored, 1);
      await m.leave();
      expect(s.nav.last, 'clear ${Routes.chatListView}');
    });

    test('settings: a backup this phone does not have is replaced only after a warning; delete asks too', () async {
      final b = FakeBackup();
      await phone(b);
      await backup.setPassword(pw);
      final s = await phone(b);
      final m = BackupViewModel();
      await m.load();
      expect(m.remote, isNotNull);
      await m.startAgain();   // (cancelled)
      expect(s.nav.last, isNull);
      FakeDialogs.of().answers.add(true);
      await m.startAgain();
      expect(s.nav.last, 'push ${Routes.backupPasswordView}');
      await backup.setPassword('a-new-one-77');
      await m.delete();   // (cancelled)
      expect(b.file, isNotNull);
      FakeDialogs.of().answers.add(true);
      await m.delete();
      expect(b.file, isNull);
      // no answer from the server: said, with a way to try again
      s.server.fail('/chat-api/backup-info', 0, 'offline');
      final off = BackupViewModel();
      await off.load();
      expect(off.loaded, isFalse);
      expect(off.loadError, t('chat.offline'));
    });
  });

  group('start and sign-out', () {
    test('after signing in: a backup is offered first; none, or no answer: home', () async {
      final b = FakeBackup();
      var s = await phone(b);
      await repo.put([plain('m1', 'one')], const []);
      await backup.setPassword(pw);
      s = await phone(b);
      await locator<StartService>().signedIn();
      expect(s.nav.last, 'clear ${Routes.restoreBackupView}');
      expect((s.nav.args.last as RestoreBackupViewArguments).start, isTrue);
      s.server.fail('/chat-api/backup-info', 500, 'no');
      await locator<StartService>().signedIn();
      expect(s.nav.last, 'clear ${Routes.chatListView}');
      b.file = null;
      b.serve(s.server);
      await locator<StartService>().signedIn();
      expect(s.nav.last, 'clear ${Routes.chatListView}');
    });

    test('app removed and installed again, still signed in: offered at start; a phone with its chats: straight home', () async {
      final b = FakeBackup();
      await phone(b);
      await backup.setPassword(pw);
      final db = OcDatabase(NativeDatabase.memory());
      var s = await phone(b, db: db, hello: false);
      await locator<StartService>().start();
      expect(s.nav.last, 'clear ${Routes.restoreBackupView}');
      s.live.emit(fixture('hello_member.json'));
      await settled();
      s = await phone(b, db: db, hello: false);
      await locator<StartService>().start();
      expect(s.nav.last, 'clear ${Routes.chatListView}');
    });

    test('sign out: backed up first; without a backup, asked before private chats are lost', () async {
      final b = FakeBackup();
      final s = await phone(b);
      bool signedIn() => locator<SessionService>().signedIn;
      await repo.put([plain('m1', 'one')], const []);
      await AccountViewModel().signOut();   // (the dialog: cancelled)
      expect(FakeDialogs.of().shown, [t('app.backup.outTitle')]);
      expect(signedIn(), isTrue);
      await backup.setPassword(pw);
      s.server.fail('/chat-api/backup-put', 0, 'offline');
      await AccountViewModel().signOut();
      expect(FakeDialogs.of().shown, hasLength(2));
      expect(signedIn(), isTrue);
      b.serve(s.server);
      await AccountViewModel().signOut();   // (nothing to lose: still asked, cancelled)
      expect(FakeDialogs.of().shown.last, t('app.signOut.title'));
      expect(signedIn(), isTrue);
      FakeDialogs.of().answers.add(true);
      final puts = b.puts;
      await AccountViewModel().signOut();
      expect(b.puts, puts + 1, reason: 'backed up first');
      expect(FakeDialogs.of().shown, hasLength(4));
      expect(signedIn(), isFalse);
    });
  });
}

ChatService get chat2 => locator<ChatService>();
