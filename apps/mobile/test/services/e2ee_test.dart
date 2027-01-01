// End-to-end encryption between phones (NEXT-STEPS A4). Each "phone" is the app started for one member over its
// own database; the services are global (one locator), so a phone is used only until the next one starts — like an
// app restart, the database (keys, sessions, opened messages) carries over. [FakeRelay] is the server for all of
// them: it keeps uploaded keys, hands out bundles (one pre-key each), relays boxes, and records what was sent.
import 'dart:ui' as ui;
import 'dart:math';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart' show MethodCall;
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/models/gif.dart';
import 'package:talkbie/models/place.dart';
import 'package:talkbie/models/poll.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart' show OcUpload;
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/backup_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/services/e2ee_service.dart';
import 'package:talkbie/services/expiry_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/notice_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/story_service.dart';
import 'package:talkbie/services/sync_service.dart';

import '../helpers/oc_phones.dart';
import '../helpers/oc_test_services.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('E2eeService', () {
    test('keys uploaded once on first start, not re-uploaded on restart', () async {
      final relay = FakeRelay();
      final db = OcDatabase(NativeDatabase.memory());

      await asUser(ana, relay: relay, db: db);
      expect(relay.keys[ana]?.identityKey, isNotNull);
      expect(relay.keys[ana]?.signedPreKey, isNotNull);
      expect(relay.keys[ana]?.preKeys, hasLength(100));
      expect(relay.keys[ana]?.uploads, 1);

      // restart with same database: keys already exist and server has 100 pre-keys
      await asUser(ana, relay: relay, db: db);
      expect(relay.keys[ana]?.uploads, 1);
      await db.close();
    });

    test('private message sealed (pre then msg, text empty), opened on other phone, kept across restart', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());

      // both sign in so both have keys on the relay
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);

      // Ana sends first message to Ben (PreKeySignalMessage)
      var anaPhone = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'Hello Ben');
      await pumpEventQueue();

      expect(relay.sent, hasLength(1));
      final s1 = relay.sent[0];
      expect(s1['text'], '');
      expect((s1['cipher'] as Map)['t'], 'pre');

      // Ben receives it, opens it, and replies (advancing the ratchet)
      final m1 = wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1);
      var benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben']);

      await benPhone.chat.send('pm:$ana', 'Hi Ana');
      await pumpEventQueue();
      final sReply = relay.sent[1];
      final mReply = wireMessage(id: sReply['id'] as String, by: ben, room: pmAnaBen, ts: 1500, sentPayload: sReply);

      // Ana opens Ben's reply and sends a second message -> now a regular SignalMessage ('msg')
      anaPhone = await asUser(ana, relay: relay, db: anaDb, pmMsgs: {ben: [m1, mReply]}, pms: [pmRel(ben)]);
      anaPhone.chat.messages('pm:$ben');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      await anaPhone.chat.send('pm:$ben', 'Second message');
      await pumpEventQueue();
      final s2 = relay.sent[2];
      expect(s2['text'], '');
      expect((s2['cipher'] as Map)['t'], 'msg');

      // Ben receives Ana's second message
      final m2 = wireMessage(id: s2['id'] as String, by: ana, room: pmAnaBen, ts: 2000, sentPayload: s2);
      benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1, mReply, m2]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben', 'Hi Ana', 'Second message']);

      // Ben restarts: messages are already in E2eePlain, opened once without re-decrypting Signal
      benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1, mReply, m2]}, pms: [pmRel(ana)]);
      expect(benPhone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben', 'Hi Ana', 'Second message']);

      await anaDb.close();
      await benDb.close();
    });

    test('backup: a new phone reads the private chat again, mine and theirs, and quotes; not without it', () async {
      final relay = FakeRelay(), backup = FakeBackup();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'Hello Ben');
      await pumpEventQueue();
      final m1 = wireMessage(id: relay.sent[0]['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: relay.sent[0]);
      var phone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)], configure: backup.serve);
      phone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await phone.chat.send('pm:$ana', 'Hi Ana');
      await pumpEventQueue();
      final m2 = wireMessage(id: relay.sent[1]['id'] as String, by: ben, room: pmAnaBen, ts: 1500, sentPayload: relay.sent[1]);
      phone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1, m2]}, pms: [pmRel(ana)], configure: backup.serve);
      expect(phone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben', 'Hi Ana']);
      await locator<BackupService>().setPassword('river-stone-42');
      expect(String.fromCharCodes(backup.file!), isNot(contains('Hello Ben')));

      // Ben's new phone: an empty database, other keys. The server's copies are sealed: it can't read them
      final newDb = OcDatabase(NativeDatabase.memory());
      phone = await asUser(ben, relay: relay, db: newDb, pmMsgs: {ana: [m1, m2]}, pms: [pmRel(ana)], configure: backup.serve);
      phone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final cant = locator<ConfigService>().t('e2ee.cantRead');
      expect(phone.chat.messages('pm:$ana').map((m) => m.text), [cant, cant]);

      expect(await locator<BackupService>().restore('river-stone-42'), 2);
      expect(phone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben', 'Hi Ana']);
      // and still after a restart, with the new phone's own keys working
      phone = await asUser(ben, relay: relay, db: newDb, pmMsgs: {ana: [m1, m2]}, pms: [pmRel(ana)], configure: backup.serve);
      expect(phone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben', 'Hi Ana']);
      await phone.chat.send('pm:$ana', 'From my new phone');
      await pumpEventQueue();
      expect((relay.sent[2]['cipher'] as Map)['t'], 'pre');
      for (final d in [anaDb, benDb, newDb]) {
        await d.close();
      }
    });

    test('attachment encrypted, SHA checked, decrypted on other phone', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);

      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      final rawPhoto = Uint8List.fromList([10, 20, 30, 40, 50]);
      final photo = OcPickedPhoto(upload: OcUpload(bytes: rawPhoto, filename: 'p.jpg', contentType: 'image/jpeg'), width: 100, height: 80);
      await anaPhone.chat.sendPhoto('pm:$ben', photo, caption: 'pic');
      await pumpEventQueue();

      expect(relay.files, hasLength(1));
      final uploadedBytes = relay.files.values.single;
      expect(uploadedBytes, isNot(equals(rawPhoto)));

      final s1 = relay.sent.single;
      final m1 = wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1);
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await pumpEventQueue();
      // the photo waits to be downloaded (`sealed:`, its size known) until the chat shows it, as the data settings say
      for (var i = 0; i < 100 && !(benPhone.chat.messages('pm:$ana').single.image?.url ?? '').startsWith('sealed:'); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        await pumpEventQueue();
      }
      final waiting = benPhone.chat.messages('pm:$ana').single.image!;
      expect(waiting.url, startsWith('sealed:'));
      expect(waiting.size, rawPhoto.length, reason: 'its own size, shown on its download button');
      expect(await benPhone.e2ee.openSealed(waiting.url), startsWith('file:'));
      await pumpEventQueue();

      final shown = benPhone.chat.messages('pm:$ana').single;
      expect(shown.text, 'pic');
      expect(shown.image?.url, startsWith('file:'));
      final decrypted = await benPhone.e2ee.fileBytes(shown.image!.url);
      expect(decrypted, rawPhoto);

      // corrupted file fails SHA check and is not written
      final camDb = OcDatabase(NativeDatabase.memory());
      await asUser(cam, relay: relay, db: camDb);
      final anaPhone2 = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone2.chat.sendPhoto('pm:$cam', photo);
      await pumpEventQueue();
      final sCam = relay.sent.last;
      final fileUrl = relay.files.keys.last;
      relay.files[fileUrl] = Uint8List.fromList([1, 2, 3, 4]); // tamper!
      final mCam = wireMessage(id: sCam['id'] as String, by: ana, room: 'pm:${ana}_$cam', ts: 2000, sentPayload: sCam);
      final camPhone = await asUser(cam, relay: relay, db: camDb, pmMsgs: {ana: [mCam]}, pms: [pmRel(ana)]);
      camPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await pumpEventQueue();
      camPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await pumpEventQueue();
      final tampered = camPhone.chat.messages('pm:$ana').single.image!.url;
      expect(tampered, startsWith('sealed:'));
      expect(await camPhone.e2ee.openSealed(tampered), isNull, reason: 'the checksum fails: nothing is written');
      expect(camPhone.chat.messages('pm:$ana').single.image!.url, startsWith('sealed:'), reason: 'still waiting: the chat offers to try again');

      await anaDb.close();
      await benDb.close();
      await camDb.close();
    });

    /// what the phone of [db] keeps of the sealed messages it opened, as text
    Future<String> keptOf(OcDatabase db) async => jsonEncode([for (final p in await E2eeRepository(db).plains()) p.json]);

    test('a real photo goes through: only a small preview travels in the message, not the whole picture', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      final raw = await noisyPhoto(500, 400);
      expect(raw.length, greaterThan(300 * 1024));
      await anaPhone.chat.sendPhoto('pm:$ben', OcPickedPhoto(upload: OcUpload(bytes: raw, filename: 'p.png', contentType: 'image/png'), width: 500, height: 400));
      await settled();
      expect(relay.sent, hasLength(1), reason: 'the server took it');
      final env = anaPhone.chat.messages('pm:$ben').last.image!;
      expect((env.w, env.h), (500, 400));
      expect(env.thumb, startsWith('data:image/'));
      await anaDb.close();
      await benDb.close();
    });

    test('view once: opened one time; the picture, its key and caption are kept by neither phone', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final raw = Uint8List.fromList([10, 20, 30, 40, 50]);
      final photo = OcPickedPhoto(upload: OcUpload(bytes: raw, filename: 'p.jpg', contentType: 'image/jpeg'), width: 100, height: 80);

      // ---- sent: nothing of it readable by the server, nor kept here
      final anaPhone = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)]);
      final anaFiles = Directory.systemTemp.createTempSync('oc-once');
      E2eeService.mediaDir = () async => anaFiles;
      await anaPhone.chat.sendPhoto('pm:$ben', photo, caption: 'my secret', once: true);
      await settled();
      final s1 = relay.sent.single;
      expect(s1, containsPair('once', true));
      expect(s1['text'], '');
      expect(s1['file'], isNotNull);
      expect(relay.files.values.single, isNot(equals(raw)));
      final mine = anaPhone.chat.messages('pm:$ben').single;
      expect((mine.image, mine.text), (null, ''));
      expect(anaPhone.chat.onceState(mine), OcOnceState.sent);
      expect(await keptOf(anaDb), allOf(contains('once'), isNot(contains('my secret')), isNot(contains('files.test'))));
      expect(await anaPhone.sync.outbox.all(), isEmpty);
      expect(anaFiles.listSync(), isEmpty);
      await expectLater(anaPhone.chat.openOnce(mine), throwsA(isA<OcError>()));

      // ---- received: no picture before it is opened, no way to copy it on
      final opened = <Map<String, Object?>>[];
      var lose = true;
      var got = {...wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, up: 1, sentPayload: s1), 'once': {'by': <String>[]}};
      Future<OcTestPhone> benOpens(Map<String, Object?> m) => asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m]}, pms: [pmRel(ana)], configure: (server) {
            server.on('/chat-api/once-open', (b) {
              opened.add(b);
              // the server did it, but its first answer never arrives
              if (lose) {
                lose = false;
                relay.files.clear();
                throw const OcError(status: 0);
              }
              return <String, Object?>{};
            });
          });
      var phone = await benOpens(got);
      phone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await pumpEventQueue();
      var m = phone.chat.messages('pm:$ana').single;
      expect((m.image, m.text), (null, ''));
      expect(phone.chat.onceState(m), OcOnceState.ready);
      expect(phone.chat.messagePreview(m), locator<ConfigService>().t('chat.photo'));
      expect(phone.chat.quoteRef(m).kind, ApiReplyRefKind.photo);
      expect((phone.chat.canSave(m), phone.chat.canChange(m)), (false, false));
      await expectLater(phone.chat.forward(m, ['pm:$cam']), throwsA(isA<OcError>()));
      expect(await phone.chat.searchMessages('secret'), isEmpty);
      expect((await BackupRepository(benDb).plains()).single.json, allOf(isNot(contains('my secret')), isNot(contains('files.test'))), reason: 'a backup could be restored to look again');

      // ---- opened: the answer is lost, so it can be tried again, without the file that is already gone
      final files = Directory.systemTemp.createTempSync('oc-once-ben');
      E2eeService.mediaDir = () async => files;
      await expectLater(phone.chat.openOnce(m), throwsA(isA<OcError>().having((e) => e.status, 'status', 0)));
      expect(phone.chat.onceState(m), OcOnceState.ready);
      final (one, two) = await (phone.chat.openOnce(m), phone.chat.openOnce(m)).wait;   // (a double tap)
      expect(one.bytes, raw);
      expect(one.caption, 'my secret');
      expect(two.bytes, raw);
      expect(opened, hasLength(2));
      expect({for (final o in opened) o['opId']}, {'once-${m.id}'});
      expect(phone.chat.onceState(phone.chat.messages('pm:$ana').single), OcOnceState.opened);
      expect(await keptOf(benDb), allOf(isNot(contains('my secret')), isNot(contains('files.test'))));
      expect(files.listSync(), isEmpty);
      await expectLater(phone.chat.openOnce(m), throwsA(isA<OcError>().having((e) => e.status, 'status', 410)));
      expect(opened, hasLength(2));

      // ---- after a restart too; and the server's copy, without its sealed bytes
      phone = await benOpens(got);
      expect(phone.chat.onceState(phone.chat.messages('pm:$ana').single), OcOnceState.opened);
      got = {...got..remove('cipher'), 'up': 2, 'once': {'by': [ben], 'over': true}};
      phone.live.emit({'type': 'msg', 'm': got});
      await settled();
      m = phone.chat.messages('pm:$ana').single;
      expect(phone.chat.onceState(m), OcOnceState.opened);
      expect(await E2eeRepository(benDb).plains(), isEmpty);
      await anaDb.close();
      await benDb.close();
    });

    test('view once is never sent plain: refused when the other phone has no keys', () async {
      final relay = FakeRelay();
      final db = OcDatabase(NativeDatabase.memory());
      final phone = await asUser(ana, relay: relay, db: db, pms: [pmRel(ben)]);
      expect(phone.chat.canOnce('pm:$ben'), isFalse);
      final photo = OcPickedPhoto(upload: OcUpload(bytes: [1, 2, 3], filename: 'p.jpg', contentType: 'image/jpeg'), width: 1, height: 1);
      await expectLater(phone.chat.sendPhoto('pm:$ben', photo, once: true), throwsA(isA<OcError>().having((e) => e.message, 'message', locator<ConfigService>().t('once.err.sealed'))));
      expect(relay.sent, isEmpty);
      expect(relay.files, isEmpty);
      expect(phone.server.paths, isNot(contains('/chat-api/image')));
      expect(phone.chat.stateOf(phone.chat.messages('pm:$ben').single), OcSendState.failed);
      await db.close();
    });

    test('a sealed message disappears at its time: off the screen, out of the database, its file deleted', () async {
      addTearDown(() => ocNow = () => DateTime.now().millisecondsSinceEpoch);
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      final photo = OcPickedPhoto(upload: OcUpload(bytes: [10, 20, 30], filename: 'p.jpg', contentType: 'image/jpeg'), width: 100, height: 80);
      await anaPhone.chat.sendPhoto('pm:$ben', photo, caption: 'goes tomorrow');
      await anaPhone.chat.send('pm:$ben', 'stays');
      await pumpEventQueue();
      final start = DateTime.now().millisecondsSinceEpoch, exp = start + 86400000;
      final goes = {...wireMessage(id: relay.sent[0]['id'] as String, by: ana, room: pmAnaBen, ts: start - 2000, sentPayload: relay.sent[0]), 'exp': exp};
      final stays = wireMessage(id: relay.sent[1]['id'] as String, by: ana, room: pmAnaBen, ts: start - 1000, sentPayload: relay.sent[1]);
      final phone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [goes, stays]}, pms: [pmRel(ana)]);
      final files = Directory.systemTemp.createTempSync('oc-timer');
      E2eeService.mediaDir = () async => files;
      phone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await pumpEventQueue();
      final shown = phone.chat.messages('pm:$ana').first;
      final at = await phone.e2ee.openSealed(shown.image!.url);
      final file = File.fromUri(Uri.parse(at!));
      expect(file.existsSync(), isTrue);
      expect(phone.chat.canSave(shown), isFalse);
      expect(jsonDecode((await BackupRepository(benDb).plains()).firstWhere((p) => p.id == shown.id).json), containsPair('exp', exp));
      final backup = await BackupRepository(benDb).plains();
      expect(await phone.sync.messages.nextExpiry(), exp);

      ocNow = () => exp;
      expect(phone.chat.messages('pm:$ana').map((m) => m.text), ['stays'], reason: 'its time has come: not shown, even before it is erased');
      expect((await BackupRepository(benDb).plains()).map((p) => p.id), [stays['id']]);
      await locator<ExpiryService>().sweep();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(file.existsSync(), isFalse);
      expect(await keptOf(benDb), allOf(contains('stays'), isNot(contains('goes tomorrow'))));
      expect(await phone.sync.messages.count(), 1);
      expect(jsonEncode((await phone.sync.state.kept())!.$1), allOf(contains(stays['id']), isNot(contains(goes['id']))));
      expect(await phone.sync.messages.nextExpiry(), isNull);

      // an old copy of it, or a backup from before, doesn't bring it back
      phone.live.emit({'type': 'msg', 'm': goes});
      await BackupRepository(benDb).put(backup, const []);
      await settled();
      expect(phone.chat.messages('pm:$ana').map((m) => m.text), ['stays']);
      expect(await keptOf(benDb), isNot(contains('goes tomorrow')));
      await anaDb.close();
      await benDb.close();
    });

    test('a video and a document are sealed, wait to be opened, and open on the other phone', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);

      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      final rawVideo = Uint8List.fromList(List.generate(300, (i) => i % 251));
      final rawDoc = Uint8List.fromList([1, 1, 2, 3, 5, 8, 13]);
      await anaPhone.chat.sendVideo(
        'pm:$ben',
        OcPickedVideo(
          upload: OcUpload(bytes: rawVideo, filename: 'video.mp4', contentType: 'video/mp4'),
          thumb: OcUpload(bytes: const [7, 7], filename: 'thumb.jpg', contentType: 'image/jpeg'),
          width: 320,
          height: 240,
          seconds: 9,
        ),
        caption: 'clip',
      );
      await pumpEventQueue();
      await anaPhone.chat.sendDocument('pm:$ben', OcPickedDoc(upload: OcUpload(bytes: rawDoc, filename: 'Notes.txt', contentType: 'text/plain'), name: 'Notes.txt', mime: 'text/plain'));
      await pumpEventQueue();

      // what went to the server is sealed: the files are encrypted, the message has no name or text of theirs
      expect(relay.files, hasLength(2));
      for (final bytes in relay.files.values) {
        expect(bytes, isNot(anyOf(equals(rawVideo), equals(rawDoc))));
      }
      expect(relay.sent, hasLength(2));

      final m1 = wireMessage(id: relay.sent[0]['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: relay.sent[0]);
      final m2 = wireMessage(id: relay.sent[1]['id'] as String, by: ana, room: pmAnaBen, ts: 1001, sentPayload: relay.sent[1]);
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1, m2]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await pumpEventQueue();
      final shown = benPhone.chat.messages('pm:$ana');
      expect(shown, hasLength(2));
      final video = shown[0], doc = shown[1];
      expect((video.text, video.video?.dur, video.video?.w, video.video?.size), ('clip', 9, 320, 300));
      expect(doc.doc?.name, 'Notes.txt');
      expect(doc.doc?.mime, 'text/plain');
      // big files wait: nothing was downloaded yet, they open on a tap
      expect(video.video?.url, startsWith('sealed:'));
      expect(doc.doc?.url, startsWith('sealed:'));
      final opened = await benPhone.e2ee.openSealed(video.video!.url);
      expect(opened, startsWith('file:'));
      expect(await benPhone.e2ee.fileBytes(opened!), rawVideo);
      final openedDoc = await benPhone.e2ee.openSealed(doc.doc!.url);
      expect(await benPhone.e2ee.fileBytes(openedDoc!), rawDoc);

      // sent on: opened here, encrypted again with a new key, marked forwarded
      final filesBefore = relay.files.length;
      final r = await benPhone.chat.forward(benPhone.chat.messages('pm:$ana')[1], ['pm:$ana']);
      await pumpEventQueue();
      expect(r.sent, 1);
      expect(relay.files.length, filesBefore + 1);
      expect(relay.files.values.last, isNot(equals(rawDoc)));

      await anaDb.close();
      await benDb.close();
    });

    test('retry sends the same sealed bytes', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);

      final attempts = <Map<String, Object?>>[];
      var failOnce = true;
      final anaPhone = await asUser(
        ana,
        relay: relay,
        db: anaDb,
        configure: (srv) {
          srv.on('/chat-api/send', (b) {
            attempts.add(Map<String, Object?>.from(b));
            if (failOnce) {
              failOnce = false;
              throw const OcError(status: 503, message: 'down');
            }
            return {'ok': true, 'id': relay.nextMsgId()};
          });
        },
      );

      await anaPhone.chat.send('pm:$ben', 'retry me');
      await pumpEventQueue();
      expect(attempts, hasLength(1));

      anaPhone.sync.now = () => DateTime.now().millisecondsSinceEpoch + 60000;
      await anaPhone.sync.run();
      await pumpEventQueue();

      expect(attempts, hasLength(2));
      expect(attempts[0]['cipher'], equals(attempts[1]['cipher']));
      expect(attempts[0]['opId'], equals(attempts[1]['opId']));

      await anaDb.close();
      await benDb.close();
    });

    for (final start in ['before the keys are used', 'with the server gone at first']) {
      test('written offline, the app closed and opened again: it goes sealed, before the stream answers ($start)', () async {
        final relay = FakeRelay();
        final anaDb = OcDatabase(NativeDatabase.memory());
        final benDb = OcDatabase(NativeDatabase.memory());
        await asUser(ben, relay: relay, db: benDb);
        // ana never wrote to ben, nor in the group: no session kept
        final first = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)], groups: [secretGroup()], configure: (srv) {
          srv.on('/chat-api/send', (_) => throw const OcError(status: 0, message: 'offline'));
          srv.on('/chat-api/keys-get', (_) => throw const OcError(status: 0, message: 'offline'));
        });
        await first.chat.send('pm:$ben', 'only for ben');
        await first.chat.send(groupRoom, 'only for us');
        await pumpEventQueue();
        expect(relay.sent, isEmpty);

        // the app opens again over the same phone: only what it kept, no `hello` yet
        final s = await setUpServices(secrets: {OcStorageKeys.token: 'tok-$ana', OcStorageKeys.name: ana}, db: anaDb);
        relay.serve(s.server, ana);
        await locator<ConfigService>().load();
        await locator<SessionService>().restore();
        if (start.startsWith('with')) {
          final up = relay.keys[ana];
          expect(up, isNotNull);
          s.server.on('/chat-api/keys-count', (_) => throw const OcError(status: 503, message: 'down'));
        }
        locator<ChatService>().attach();
        await locator<ChatService>().keptLoaded;
        await settled();
        await locator<SyncService>().run();
        // (a reply written in a notification takes the same way)
        expect(await locator<NoticeService>().reply('pm:$ben', 'from the notification', key: 'reply-key-1'), {'ok': true});
        await pumpEventQueue();

        expect(relay.sent, hasLength(3));
        for (final m in relay.sent) {
          expect(m['cipher'], isNotNull, reason: 'sent plain: $m');
          expect(m['text'], '');
        }
        await anaDb.close();
        await benDb.close();
      });
    }

    // the server can't read them: without this a notification only says "New message"
    test('a notification says what an encrypted message says, with the app closed: private and group', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ben, relay: relay, db: benDb, pms: [pmRel(ana)], groups: [secretGroup()]);
      await SyncStateRepository(benDb).setCursor(5);
      final a = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)], groups: [secretGroup()]);
      await a.chat.send('pm:$ben', 'Are you coming tonight?');
      await a.chat.send(groupRoom, 'Bring the ball');
      await until(() => relay.sent.length == 2);

      // Ben's phone: the app is started by the push, without its screen (no stream, no `hello`)
      NoticeService.opensIn = const Duration(seconds: 6);
      final s = await setUpServices(secrets: {OcStorageKeys.token: 'tok-$ben', OcStorageKeys.name: ben}, db: benDb);
      relay.serve(s.server, ben);
      final got = [
        for (final (i, m) in relay.sent.indexed) wireMessage(id: m['id'] as String, by: ana, room: m['pmTo'] == null ? groupRoom : pmAnaBen, ts: 1000 + i, sentPayload: m),
        // (one no key here opens)
        wireMessage(id: 'broken1', by: ana, room: pmAnaBen, ts: 1100, sentPayload: {'text': '', 'cipher': {'t': 'msg', 'b': base64Encode(List.filled(80, 7)), 'n': 1}}),
      ];
      s.server.on('/chat-api/sync', (b) => {'cursor': 9, 'more': false, 'inbox': true, 'messages': b['cursor'] == 9 ? <Object?>[] : got});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      final n = locator<NoticeService>();
      Future<Object?> said(String id) => n.handle(MethodCall('read', {'room': 'pm:$ana', 'id': id}));
      expect(await Future.wait([said(relay.sent[0]['id'] as String), said(relay.sent[1]['id'] as String)]), [
        {'said': 'Are you coming tonight?'},
        {'said': 'Bring the ball'},
      ]);
      NoticeService.opensIn = const Duration(milliseconds: 400);
      expect(await said('broken1'), isNull, reason: 'the notification keeps "New message", not an error line');
      expect(await said('unknown'), isNull);
      expect(locator<ChatService>().unread('pm:$ana'), greaterThan(0), reason: 'shown in a notification is not read');
      await anaDb.close();
      await benDb.close();
    });

    test('edit re-seals the message and opens as updated text on other phone', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);

      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'before edit');
      await pumpEventQueue();

      final s1 = relay.sent.single;
      final sentMsg = ApiMessage.fromJson(wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1));
      anaPhone.live.emit({'type': 'msg', 'm': sentMsg.toJson()});
      await settled();
      await pumpEventQueue();

      // Ben opens original
      var benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [sentMsg.toJson()]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages('pm:$ana').single.text, 'before edit');

      // Ana edits (her phone again: what she sent is kept opened on it)
      final anaAgain = await asUser(ana, relay: relay, db: anaDb, pmMsgs: {ben: [sentMsg.toJson()]}, pms: [pmRel(ben)]);
      expect(anaAgain.chat.messages('pm:$ben').single.text, 'before edit');
      await anaAgain.chat.edit(anaAgain.chat.messages('pm:$ben').single, 'after edit');
      await pumpEventQueue();
      expect(relay.edits, hasLength(1));
      final ed = relay.edits.single;
      expect(ed['text'], '');
      expect(ed['cipher'], isNotNull);

      // Ben receives edited message (new cipher, higher up)
      final editedMsg = wireMessage(
        id: s1['id'] as String,
        by: ana,
        room: pmAnaBen,
        ts: 1000,
        sentPayload: {'text': '', 'cipher': ed['cipher']},
        up: 2000,
      );
      benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [sentMsg.toJson()]}, pms: [pmRel(ana)]);
      benPhone.live.emit({'type': 'msg', 'm': editedMsg});
      await settled();
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();

      expect(benPhone.chat.messages('pm:$ana').single.text, 'after edit');

      await anaDb.close();
      await benDb.close();
    });

    test('other side without keys goes plain', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final anaPhone = await asUser(ana, relay: relay, db: anaDb);

      await anaPhone.chat.send('pm:$ben', 'plain hello');
      await pumpEventQueue();

      final s1 = relay.sent.single;
      expect(s1['text'], 'plain hello');
      expect(s1['cipher'], isNull);

      await anaDb.close();
    });

    test('group: sender key boxes, skm opened, message arriving before key waits and opens after inbox, member removed rotates key', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      final camDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      await asUser(cam, relay: relay, db: camDb);

      final groupJson = secretGroup();

      // Ana sends to encrypted group
      var anaPhone = await asUser(ana, relay: relay, db: anaDb, groups: [groupJson]);
      await anaPhone.chat.send(groupRoom, 'Group hi!');
      await pumpEventQueue();

      final s1 = relay.sent.single;
      expect((s1['cipher'] as Map)['t'], 'skm');
      expect(s1['text'], '');
      expect(relay.inbox[ben], hasLength(1));
      expect(relay.inbox[cam], hasLength(1));

      // Ben starts WITHOUT fetching inbox first (simulate message arriving before key)
      final m1 = wireMessage(id: s1['id'] as String, by: ana, room: groupRoom, ts: 1000, sentPayload: s1);
      final savedBenInbox = List<Map<String, Object?>>.from(relay.inbox[ben]!);
      relay.inbox[ben] = [];

      final benPhone = await asUser(ben, relay: relay, db: benDb, groups: [groupJson], gMsgs: {groupId: [m1]});
      expect(benPhone.chat.messages(groupRoom).single.text, 'Waiting for this message. This may take a while.');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages(groupRoom).single.text, 'Waiting for this message. This may take a while.');

      // Now inbox box arrives
      relay.inbox[ben] = savedBenInbox;
      await benPhone.e2ee.fetchInbox();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages(groupRoom).single.text, 'Group hi!');

      // Cam is removed from the group -> Ana's next message rotates sender key and does NOT send box to Cam
      relay.groupMembers = [ana, ben];
      relay.inbox[ben]?.clear();
      relay.inbox[cam]?.clear();
      anaPhone = await asUser(ana, relay: relay, db: anaDb, groups: [groupJson]);
      await anaPhone.chat.send(groupRoom, 'After Cam left');
      await pumpEventQueue();

      expect(relay.inbox[ben], hasLength(1), reason: 'new sender key sent to remaining member Ben');
      expect(relay.inbox[cam] ?? [], isEmpty, reason: 'removed member Cam does not get new key');

      // Ben (his phone again) gets the new key from his boxes and opens the new message
      final s2 = relay.sent.last;
      expect((s2['cipher'] as Map)['t'], 'skm');
      final m2 = wireMessage(id: s2['id'] as String, by: ana, room: groupRoom, ts: 2000, sentPayload: s2);
      final benAgain = await asUser(ben, relay: relay, db: benDb, groups: [groupJson], gMsgs: {groupId: [m1, m2]});
      benAgain.chat.messages(groupRoom);
      for (var i = 0; i < 20 && benAgain.chat.messages(groupRoom).last.text != 'After Cam left'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(benAgain.chat.messages(groupRoom).map((m) => m.text), ['Group hi!', 'After Cam left']);

      await anaDb.close();
      await benDb.close();
      await camDb.close();
    });

    test('a message still waiting when I scroll up says its words once its key comes', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      await asUser(cam, relay: relay, db: memoryDb());
      final anaPhone = await asUser(ana, relay: relay, db: anaDb, groups: [secretGroup()]);
      await anaPhone.chat.send(groupRoom, 'Group hi!');
      await pumpEventQueue();
      final m1 = wireMessage(id: relay.sent.single['id'] as String, by: ana, room: groupRoom, ts: 1000, sentPayload: relay.sent.single);
      final box = List<Map<String, Object?>>.from(relay.inbox[ben]!);
      relay.inbox[ben] = [];
      final phone = await asUser(ben, relay: relay, db: benDb, groups: [secretGroup()], gMsgs: {groupId: [m1]}, configure: (s) => s.on('/chat-api/history', (_) => {'ok': true, 'list': const <Object?>[], 'profiles': const <String, Object?>{}, 'more': false}));
      phone.chat.messages(groupRoom);
      await until(() => relay.inbox[ben]!.isEmpty);
      await phone.chat.loadOlder(groupRoom);
      relay.inbox[ben] = box;
      await phone.e2ee.fetchInbox();
      await until(() => phone.e2ee.isOpen(phone.chat.messages(groupRoom).single) == true);
      expect(phone.chat.messages(groupRoom).single.text, 'Group hi!');
      await anaDb.close();
      await benDb.close();
    });

    test('security code is identical on both phones; keyChanged resets session and marks code changed', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);

      var anaPhone = await asUser(ana, relay: relay, db: anaDb);
      final codeOnAna = await anaPhone.e2ee.securityCode(ben);
      var benPhone = await asUser(ben, relay: relay, db: benDb);
      final codeOnBen = await benPhone.e2ee.securityCode(ana);

      expect(codeOnAna, isNotNull);
      expect(codeOnAna, equals(codeOnBen));
      expect(codeOnAna!.replaceAll(' ', ''), hasLength(60));

      // Ben signs in on a brand-new phone (new database -> new identity key)
      final benNewDb = OcDatabase(NativeDatabase.memory());
      relay.keys.remove(ben);
      await asUser(ben, relay: relay, db: benNewDb);

      // Ana receives keyChanged
      anaPhone = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone.e2ee.keysChanged([ben]);
      expect(anaPhone.e2ee.codeChanged(ben), isTrue);

      // Ana can still send to Ben's new phone (new session established)
      await anaPhone.chat.send('pm:$ben', 'To new phone');
      await pumpEventQueue();
      final sNew = relay.sent.last;
      expect((sNew['cipher'] as Map)['t'], 'pre');

      final benNewPhone = await asUser(ben, relay: relay, db: benNewDb, pmMsgs: {
        ana: [wireMessage(id: sNew['id'] as String, by: ana, room: pmAnaBen, ts: 3000, sentPayload: sNew)],
      }, pms: [pmRel(ana)]);
      benNewPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benNewPhone.chat.messages('pm:$ana').single.text, 'To new phone');

      await anaPhone.e2ee.seenCode(ben);
      expect(anaPhone.e2ee.codeChanged(ben), isFalse);

      await anaDb.close();
      await benDb.close();
      await benNewDb.close();
    });

    test('damaged cipher shows cantRead', () async {
      final relay = FakeRelay();
      final benDb = OcDatabase(NativeDatabase.memory());
      final badMsg = {
        'id': 'bad1',
        'by': ana,
        'text': '',
        'ts': 1000,
        'room': pmAnaBen,
        'reply': null,
        'reactions': <String, Object?>{},
        'cipher': {'t': 'msg', 'b': base64Encode([1, 2, 3, 4, 5])},
      };
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [badMsg]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();

      expect(benPhone.chat.messages('pm:$ana').single.text, "This message can't be read on this phone.");
      await benDb.close();
    });

    test('report sends plain text of sealed message', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);

      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'offensive text');
      await pumpEventQueue();

      final s1 = relay.sent.single;
      final m1 = wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1);
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();

      final opened = benPhone.chat.messages('pm:$ana').single;
      await benPhone.chat.report(opened, reason: ApiReportInputReason.abuse, note: 'bad');

      expect(relay.reports, hasLength(1));
      expect(relay.reports.single['id'], s1['id']);
      expect(relay.reports.single['plain'], 'offensive text');

      await anaDb.close();
      await benDb.close();
    });

    test('a link preview travels inside the sealed message: the server never gets it with the message', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'See https://a.example', preview: ApiMessagePreview.fromJson({'url': 'https://a.example', 'title': 'A page', 'site': 'a.example'}));
      await pumpEventQueue();
      final sent = relay.sent.single;
      expect(sent['cipher'], isNotNull);
      expect('$sent', isNot(contains('a.example')));
      final m1 = wireMessage(id: sent['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: sent);
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final got = benPhone.chat.messages('pm:$ana').single;
      expect((got.text, got.preview?.title, got.preview?.url), ('See https://a.example', 'A page', 'https://a.example'));
      await anaDb.close();
      await benDb.close();
    });

    test('a poll in an encrypted chat: the server sees neither the question, the answers nor the votes', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      var anaPhone = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)]);
      await anaPhone.chat.sendPoll('pm:$ben', 'Pizza or pasta?', ['Pizza', 'Pasta']);
      await pumpEventQueue();
      final sent = relay.sent.single, id = sent['id'] as String;
      expect([sent['cipher'] != null, sent['poll'], sent['text']], [true, <String, Object?>{}, '']);
      expect('$sent', isNot(contains('Pasta')));

      Map<String, Object?> wire(Map<String, String> votes, int up) => {...wireMessage(id: id, by: ana, room: pmAnaBen, ts: 1000, sentPayload: sent, up: up), 'poll': {'votes': votes}};
      final cast = <Map<String, Object?>>[];
      void takes(FakeServer s) => s.on('/chat-api/poll-vote', (b) {
            cast.add(b);
            return <String, Object?>{};
          });
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [wire({}, 1)]}, pms: [pmRel(ana)], configure: takes);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final poll = OcPoll.of(benPhone.chat.messages('pm:$ana').single)!;
      expect([benPhone.chat.messages('pm:$ana').single.text, poll.options, poll.multi], ['Pizza or pasta?', ['Pizza', 'Pasta'], false]);
      await benPhone.chat.vote(id, {1});
      expect(OcPoll.of(benPhone.chat.messages('pm:$ana').single)!.choiceOf(ben), {1}, reason: 'at once');
      final sealed = cast.single['sealed'] as String;
      expect((cast.single['choice'], sealed.length >= 20), (null, true));

      // Ana's phone opens it. Ben's vote put under her name, or one that isn't sealed, counts for nothing
      anaPhone = await asUser(ana, relay: relay, db: anaDb, pmMsgs: {ben: [wire({ben: sealed, ana: sealed, cam: '0'}, 2)]}, pms: [pmRel(ben)]);
      anaPhone.chat.messages('pm:$ben');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final seen = OcPoll.of(anaPhone.chat.messages('pm:$ben').single)!;
      expect([seen.voters, seen.people], [[<String>[], [ben]], 1]);
      await anaDb.close();
      await benDb.close();
    });

    test('a place and a contact in an encrypted chat: the server sees neither', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)]);
      await anaPhone.chat.sendPlace('pm:$ben', const OcPlace(lat: -1.95012, lng: 30.06124, acc: 12, name: 'Kimironko'));
      await anaPhone.chat.sendContact('pm:$ben', cam);
      await pumpEventQueue();
      expect(relay.sent, hasLength(2));
      for (final sent in relay.sent) {
        expect([sent['cipher'] != null, sent['loc'], sent['contact'], sent['text']], [true, null, null, '']);
        expect('$sent', isNot(anyOf(contains('Kimironko'), contains('30.06'), contains(cam))));
      }
      final wires = [for (final (i, x) in relay.sent.indexed) wireMessage(id: x['id'] as String, by: ana, room: pmAnaBen, ts: 1000 + i, sentPayload: x)];
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: wires}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final got = benPhone.chat.messages('pm:$ana');
      expect(OcPlace.of(got.first)!.toJson(), {'lat': -1.95012, 'lng': 30.06124, 'acc': 12, 'name': 'Kimironko'});
      expect([got.last.contact?.uid, got.last.loc, got.first.contact], [cam, null, null]);
      await anaDb.close();
      await benDb.close();
    });

    test('a GIF in an encrypted chat: the server sees nothing of it; an address elsewhere is never loaded', () async {
      const goal = OcGif(url: 'https://static.klipy.com/ii/a/goal.webp', w: 498, h: 280, title: 'Goal');
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)]);
      await anaPhone.chat.sendGif('pm:$ben', goal);
      await anaPhone.chat.sendGif('pm:$ben', const OcGif(url: 'https://evil.example/see-who-looks.webp', w: 9, h: 9));
      await pumpEventQueue();
      expect(relay.sent, hasLength(2));
      for (final sent in relay.sent) {
        expect([sent['cipher'] != null, sent['gif'], sent['text']], [true, null, '']);
        expect('$sent', isNot(anyOf(contains('klipy'), contains('Goal'), contains('evil'))));
      }
      final wires = [for (final (i, x) in relay.sent.indexed) wireMessage(id: x['id'] as String, by: ana, room: pmAnaBen, ts: 1000 + i, sentPayload: x)];
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: wires}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final got = benPhone.chat.messages('pm:$ana');
      expect([OcGif.of(got.first)?.toJson(), got.first.text], [goal.toJson(), 'GIF']);
      expect([got.last.gif, got.last.text], [null, 'GIF']);
      await anaDb.close();
      await benDb.close();
    });

    test('a sealed message with a link is not sent on to a chat where links are not allowed', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)]);
      await anaPhone.chat.send('pm:$ben', 'See https://a.example');
      await pumpEventQueue();
      final m1 = wireMessage(id: relay.sent.single['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: relay.sent.single);
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final r = await benPhone.chat.forward(benPhone.chat.messages('pm:$ana').single, ['lounge', 'pm:$ana']);
      await pumpEventQueue();
      expect((r.sent, r.failed.map((f) => f.to).toList().join()), (1, 'lounge'));
      await anaDb.close();
      await benDb.close();
    });

    test('a quote travels inside the sealed answer: shown even on a phone that never had the quoted message', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      final photo = ApiMessage.fromJson({
        'id': '6b1e9c1c968bc6553d7415c1', 'by': ben, 'text': '', 'ts': 900, 'room': pmAnaBen, 'reply': null, 'reactions': <String, Object?>{},
        'image': {'url': '/api/x.webp', 'w': 10, 'h': 10, 'thumb': 'data:image/webp;base64,AAAA'},
      });
      await anaPhone.chat.send('pm:$ben', 'Lovely', replyTo: photo);
      await pumpEventQueue();
      final sent = relay.sent.single;
      expect('$sent', isNot(contains('base64,AAAA')));
      final m1 = wireMessage(id: sent['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: sent,
          reply: {'id': photo.id, 'by': ben, 'text': ''});   // (all the server knows)
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final got = benPhone.chat.messages('pm:$ana').single;
      expect((got.text, got.reply?.kind, got.reply?.thumb, got.reply?.by), ('Lovely', ApiReplyRefKind.photo, 'data:image/webp;base64,AAAA', ben));
      await anaDb.close();
      await benDb.close();
    });

    test('forwarding a sealed message: the phone seals it again for the new chat, marked forwarded', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      final camDb = OcDatabase(NativeDatabase.memory());
      await asUser(ana, relay: relay, db: anaDb);
      await asUser(ben, relay: relay, db: benDb);
      await asUser(cam, relay: relay, db: camDb);

      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'Worth sharing');
      await pumpEventQueue();
      final m1 = wireMessage(id: relay.sent[0]['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: relay.sent[0]);

      // Ben opens it, then forwards it to Cam: the server isn't asked to copy it (it can't read it)
      final benPhone = await asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana), pmRel(cam)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final shown = benPhone.chat.messages('pm:$ana').single;
      expect(shown.text, 'Worth sharing');
      final r = await benPhone.chat.forward(shown, ['pm:$cam']);
      await pumpEventQueue();
      expect(r.sent, 1);
      expect(r.failed, isEmpty);
      expect(benPhone.server.paths, isNot(contains('/chat-api/forward')));
      final s2 = relay.sent.last;
      expect(s2['pmTo'], cam);
      expect(s2['text'], '');
      expect(s2['cipher'], isNotNull);

      // Cam opens it: the same text, marked forwarded
      const pmBenCam = 'pm:${ben}_$cam';
      final m2 = wireMessage(id: s2['id'] as String, by: ben, room: pmBenCam, ts: 2000, sentPayload: s2);
      final camPhone = await asUser(cam, relay: relay, db: camDb, pmMsgs: {ben: [m2]}, pms: [pmRel(ben)]);
      camPhone.chat.messages('pm:$ben');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      final got = camPhone.chat.messages('pm:$ben').single;
      expect(got.text, 'Worth sharing');
      expect(got.fwd, isTrue);

      await anaDb.close();
      await benDb.close();
      await camDb.close();
    });

    test('sign-out wipes E2EE keys and opened plaintexts', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final anaPhone = await asUser(ana, relay: relay, db: anaDb);
      expect(await anaPhone.e2ee.store.hasIdentity(), isTrue);

      await anaPhone.chat.signedOut();
      expect(await anaPhone.e2ee.store.hasIdentity(), isFalse);
      expect(await E2eeRepository(anaDb).plains(), isEmpty);

      await anaDb.close();
    });

    test('database v2 to v3 migration creates e2ee_store and e2ee_plain while keeping existing messages', () async {
      final db = OcDatabase(NativeDatabase.memory(setup: (raw) {
        raw.execute('''
          PRAGMA user_version = 2;
          CREATE TABLE messages (id TEXT NOT NULL PRIMARY KEY, room TEXT NOT NULL, ts INTEGER NOT NULL, up INTEGER NOT NULL DEFAULT 0, json TEXT NOT NULL);
          CREATE TABLE hidden_messages (id TEXT NOT NULL PRIMARY KEY, room TEXT NOT NULL, at INTEGER NOT NULL);
          CREATE TABLE outbox (op_id TEXT NOT NULL PRIMARY KEY, client_id TEXT NOT NULL UNIQUE, room TEXT NOT NULL, kind TEXT NOT NULL, payload TEXT NOT NULL, file BLOB, local TEXT NOT NULL, state TEXT NOT NULL DEFAULT 'pending', attempts INTEGER NOT NULL DEFAULT 0, next_at INTEGER NOT NULL DEFAULT 0, last_error TEXT, created_at INTEGER NOT NULL);
          CREATE TABLE profiles (id TEXT NOT NULL PRIMARY KEY, json TEXT NOT NULL);
          CREATE TABLE key_values (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL);
          INSERT INTO messages (id, room, ts, up, json) VALUES ('m1', 'lounge', 100, 0, '{"id":"m1","by":"ben","text":"kept","ts":100,"room":"lounge","reactions":{}}');
        ''');
      }));

      final tables = await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'table'").get();
      final names = {for (final r in tables) r.read<String>('name')};
      expect(names, containsAll(['e2ee_store', 'e2ee_plain']));

      final kept = await MessageRepository(db).recent();
      expect(kept['lounge']!.single.text, 'kept');

      await E2eeRepository(db).put('meta', 'test', const [1, 2]);
      expect(await E2eeRepository(db).get('meta', 'test'), [1, 2]);

      await db.close();
    });
  });

  group('encrypted stories', () {
    test('a story for contacts: encrypted on the poster\'s phone, its keys sealed for each viewer, opened on theirs', () async {
      final relay = FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await asUser(ben, relay: relay, db: benDb);   // (ben's keys are on the server)
      Map<String, Object?>? posted;
      final story = <String, Object?>{};
      final anaPhone = await asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)], configure: (server) {
        server.on('/chat-api/story-post', (b) {
          posted = b;
          final files = server.uploads.last.$2;
          for (final e in files.entries) {
            relay.files['https://files.test/${e.key}'] = Uint8List.fromList(e.value.bytes);
          }
          story.addAll({
            'id': 'eeeeeeeeeeeeeeeeeeeeeee5', 'kind': 'photo', 'sealed': true, 'cipher': jsonDecode(b['cipher'] as String),
            'file': {'url': 'https://files.test/file', 'size': files['file']!.bytes.length, 'sha256': b['sha256']},
            'url': null, 'thumb': null, 'text': '', 'gradient': null, 'font': null, 'overlay': null, 'duration': null,
            'at': DateTime.now().millisecondsSinceEpoch, 'expiresAt': DateTime.now().millisecondsSinceEpoch + 3600000,
            'replies': true, 'seen': false, 'reaction': null,
          });
          return {'id': story['id'], 'expiresAt': story['expiresAt'], 'viewers': [ben]};
        });
        server.on('/chat-api/stories', (_) => {'feed': <Object?>[], 'profiles': <String, Object?>{}});
      });
      final photo = [9, 8, 7, 6, 5, 4, 3, 2, 1];
      await locator<StoryService>().post(OcStoryDraft.photo(file: OcUpload(bytes: photo, filename: 'p.png', contentType: 'image/png'), text: 'Sunset at the lake'), const OcStoryOptions());
      // the server got only encrypted bytes and no words
      expect(posted!['sealed'], 'true');
      expect(posted!.containsKey('text'), isFalse);
      expect(relay.files['https://files.test/file'], isNot(photo));
      expect(jsonEncode(posted), isNot(contains('Sunset')));
      expect(relay.inbox[ben]!.single['kind'], 'story');
      expect(relay.inbox[ben]!.single['room'], 'story:${story['id']}');
      expect(anaPhone.e2ee.on, isTrue);

      // ben's phone: the box, then the feed
      await asUser(ben, relay: relay, db: benDb, configure: (server) {
        server.on('/chat-api/stories', (_) => {
              'feed': [{'uid': ana, 'items': [story], 'unseen': true, 'last': 1}],
              'profiles': <String, Object?>{},
            });
      });
      final stories = locator<StoryService>();
      await stories.refresh();
      for (var i = 0; i < 20 && stories.of(ana).isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      final shown = stories.of(ana).single;
      expect(shown.text, 'Sunset at the lake');
      expect(shown.url, startsWith('file:'));
      expect(await File.fromUri(Uri.parse(shown.url!)).readAsBytes(), photo);
      await anaDb.close();
      await benDb.close();
    });

    test('without the keys (they never came) the story is not shown', () async {
      final relay = FakeRelay();
      final db = OcDatabase(NativeDatabase.memory());
      final now = DateTime.now().millisecondsSinceEpoch;
      await asUser(ben, relay: relay, db: db, configure: (server) {
        server.on('/chat-api/stories', (_) => {
              'feed': [
                {'uid': ana, 'items': [{'id': 'eeeeeeeeeeeeeeeeeeeeeee6', 'kind': 'text', 'sealed': true, 'cipher': {'v': 1, 'b': 'AAAA'}, 'url': null, 'thumb': null, 'text': '', 'at': now, 'expiresAt': now + 3600000, 'replies': true, 'seen': false}], 'unseen': true, 'last': 1},
              ],
              'profiles': <String, Object?>{},
            });
      });
      final stories = locator<StoryService>();
      await stories.refresh();
      await pumpEventQueue();
      expect(stories.of(ana), isEmpty);
      expect(stories.others, isEmpty);
      await db.close();
    });
  });
}

/// a picture that doesn't pack small, as a camera's: PNG bytes
Future<Uint8List> noisyPhoto(int w, int h) async {
  final r = Random(3), px = Uint8List.fromList([for (var i = 0; i < w * h; i++) ...[r.nextInt(256), r.nextInt(256), r.nextInt(256), 255]]);
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, done.complete);
  return (await (await done.future).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}
