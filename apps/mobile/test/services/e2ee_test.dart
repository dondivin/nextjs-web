// End-to-end encryption between phones (NEXT-STEPS A4). Each "phone" is the app started for one member over its
// own database; the services are global (one locator), so a phone is used only until the next one starts — like an
// app restart, the database (keys, sessions, opened messages) carries over. [_FakeRelay] is the server for all of
// them: it keeps uploaded keys, hands out bundles (one pre-key each), relays boxes, and records what was sent.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/api/generated/api_client.g.dart' show OcUpload;
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/api_service.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/db/oc_database.dart';
import 'package:oddsclub/services/db/oc_repositories.dart';
import 'package:oddsclub/services/e2ee_service.dart';
import 'package:oddsclub/services/media_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/story_service.dart';
import 'package:oddsclub/services/sync_service.dart';

import '../helpers/oc_test_services.dart';

const ana = 'aaaaaaaaaaaaaaaaaaaaaaa1', ben = 'bbbbbbbbbbbbbbbbbbbbbbb2', cam = 'ccccccccccccccccccccccc3';
const pmAnaBen = 'pm:${ana}_$ben';
const groupId = 'dddddddddddddddddddddd44';
const groupRoom = 'g:$groupId';

class _Keys {
  String? identityKey;
  int? registrationId;
  Map<String, Object?>? signedPreKey;
  final preKeys = <Map<String, Object?>>[];
  int uploads = 0;
}

/// The server, shared by every phone of a test.
class _FakeRelay {
  final keys = <String, _Keys>{};
  final sent = <Map<String, Object?>>[];
  final edits = <Map<String, Object?>>[];
  final reports = <Map<String, Object?>>[];
  final inbox = <String, List<Map<String, Object?>>>{};
  final files = <String, Uint8List>{};
  var groupMembers = [ana, ben, cam];
  int _n = 0;

  String nextMsgId() => '6c${(++_n).toRadixString(16).padLeft(22, '0')}';

  /// the calls of [me]'s phone
  void serve(FakeServer server, String me) {
    server.on('/chat-api/keys-upload', (b) {
      final k = keys.putIfAbsent(me, _Keys.new);
      k.uploads++;
      final id = b['identityKey'] as String?;
      if (id != null && id != k.identityKey) k.preKeys.clear();   // a new identity: the old pre-keys go
      if (id != null) k.identityKey = id;
      if (b['registrationId'] != null) k.registrationId = b['registrationId'] as int;
      if (b['signedPreKey'] != null) k.signedPreKey = (b['signedPreKey'] as Map).cast<String, Object?>();
      k.preKeys.addAll([for (final p in (b['preKeys'] as List? ?? const [])) (p as Map).cast<String, Object?>()]);
      return _count(me);
    });
    server.on('/chat-api/keys-count', (_) => _count(me));
    server.on('/chat-api/keys-get', (b) {
      final want = [?b['uid'] as String?, ...?(b['uids'] as List?)?.cast<String>()];
      final bundles = <Object?>[], missing = <String>[];
      for (final u in want) {
        final k = keys[u];
        if (k == null || k.identityKey == null) {
          missing.add(u);
          continue;
        }
        bundles.add({
          'uid': u,
          'deviceId': 'dev-$u',
          'registrationId': k.registrationId,
          'identityKey': k.identityKey,
          'signedPreKey': k.signedPreKey,
          'preKey': k.preKeys.isEmpty ? null : k.preKeys.removeAt(0),
        });
      }
      return {'bundles': bundles, 'missing': missing};
    });
    server.on('/chat-api/inbox-send', (b) {
      final box = {'id': 'box-${++_n}', 'from': me, 'kind': b['kind'], 'room': b['room'], 'body': b['body'], 'at': DateTime.now().millisecondsSinceEpoch};
      (inbox[b['to'] as String] ??= []).add(box);
      return {'id': box['id']};
    });
    server.on('/chat-api/inbox', (_) => {'items': List.of(inbox[me] ?? const []), 'more': false});
    server.on('/chat-api/inbox-ack', (b) {
      final ids = (b['ids'] as List).toSet();
      inbox[me]?.removeWhere((x) => ids.contains(x['id']));
      return {'removed': ids.length};
    });
    server.on('/chat-api/send', (b) {
      final id = nextMsgId();
      sent.add({...b, 'id': id});
      return {'id': id};
    });
    server.on('/chat-api/file', (b) {
      final bytes = Uint8List.fromList(server.uploads.last.$2.values.first.bytes);
      final url = 'https://files.test/f${++_n}';
      files[url] = bytes;
      return {'id': 'file${_n.toString().padLeft(20, '0')}', 'url': url, 'size': bytes.length, 'kind': b['kind'], 'sha256': b['sha256']};
    });
    server.on('/chat-api/edit', (b) {
      edits.add(b);
      return {'edited': DateTime.now().millisecondsSinceEpoch};
    });
    server.on('/chat-api/report', (b) {
      reports.add(b);
      return <String, Object?>{};
    });
    server.on('/chat-api/room-info', (b) => {
          'id': b['id'],
          'name': 'Secret Group',
          'description': '',
          'rules': '',
          'kind': 'group',
          'join': 'invite',
          'createdAt': '2026-12-15T00:00:00.000Z',
          'members': [for (final u in groupMembers) {'uid': u, 'role': 'member'}],
          'profiles': <String, Object?>{},
        });
    server.on('/chat-api/receipt', (_) => {'ok': true});
    server.on('/chat-api/presence', (_) => {'ok': true});
    server.on('/chat-api/profiles', (_) => {'profiles': <String, Object?>{}});
  }

  Map<String, Object?> _count(String me) {
    final k = keys[me];
    return {'identity': k?.identityKey != null, 'preKeys': k?.preKeys.length ?? 0, 'signedPreKeyId': k?.signedPreKey?['keyId'], 'max': 200};
  }
}

/// One member's phone, started (keys ready, boxes taken).
class _Phone {
  _Phone(this.server, this.live);
  final FakeServer server;
  final FakeLive live;
  ChatService get chat => locator<ChatService>();
  E2eeService get e2ee => locator<E2eeService>();
  SyncService get sync => locator<SyncService>();
}

/// Start the app as [me] over [db], with a `hello` holding these chats; [configure] may replace calls.
Future<_Phone> _asUser(
  String me, {
  required _FakeRelay relay,
  required OcDatabase db,
  Map<String, List<Map<String, Object?>>> pmMsgs = const {},
  List<Map<String, Object?>> pms = const [],
  List<Map<String, Object?>> groups = const [],
  Map<String, List<Map<String, Object?>>> gMsgs = const {},
  void Function(FakeServer server)? configure,
}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 'tok-$me', OcStorageKeys.name: me}, db: db);
  relay.serve(s.server, me);
  configure?.call(s.server);
  locator<ApiService>().download = (url) async => relay.files[url] ?? (throw OcError(status: 404, message: 'no file', path: url));
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  final hello = fixture('hello_member.json')
    ..['uid'] = me
    ..['messages'] = <Object?>[]
    ..['myDm'] = <Object?>[]
    ..['pms'] = pms
    ..['pmMsgs'] = pmMsgs
    ..['groups'] = groups
    ..['gMsgs'] = gMsgs
    ..['profiles'] = <String, Object?>{}
    ..['peers'] = <Object?>[]
    ..['receipts'] = <Object?>[];
  s.live.emit(hello);
  await settled();
  await pumpEventQueue();
  await locator<E2eeService>().start(uid: me, staff: false);   // (also started by the hello: waits for it)
  await pumpEventQueue();
  return _Phone(s.server, s.live);
}

/// an accepted private chat with [other]
Map<String, Object?> pmRel(String other) => {'uid': other, 'status': 'accepted', 'id': 'rel-$other', 'at': 1, 'lastSeen': 0};

/// the encrypted private group of ana, ben and cam
Map<String, Object?> secretGroup({int members = 3}) => {
      'id': groupId,
      'name': 'Secret Group',
      'description': '',
      'rules': '',
      'kind': 'group',
      'join': 'invite',
      'members': members,
      'status': 'joined',
      'canRead': true,
      'canPost': true,
      'isAdmin': false,
      'isOwner': false,
      'owned': false,
      'media': {'view': 'everyone', 'save': true},
      'vis': 'private',
      'preview': false,
      'forward': true,
      'questions': const <Object?>[],
      'answered': true,
      'e2ee': true,
    };

Map<String, Object?> wireMessage({
  required String id,
  required String by,
  required String room,
  required int ts,
  required Map<String, Object?> sentPayload,
  int? up,
}) =>
    {
      'id': id,
      'by': by,
      'text': sentPayload['text'] ?? '',
      'ts': ts,
      'room': room,
      'reply': null,
      'reactions': <String, Object?>{},
      if (sentPayload['cipher'] != null) 'cipher': sentPayload['cipher'],
      if (sentPayload['clientId'] != null) 'clientId': sentPayload['clientId'],
      'up': ?up,
    };

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('E2eeService', () {
    test('keys uploaded once on first start, not re-uploaded on restart', () async {
      final relay = _FakeRelay();
      final db = OcDatabase(NativeDatabase.memory());

      await _asUser(ana, relay: relay, db: db);
      expect(relay.keys[ana]?.identityKey, isNotNull);
      expect(relay.keys[ana]?.signedPreKey, isNotNull);
      expect(relay.keys[ana]?.preKeys, hasLength(100));
      expect(relay.keys[ana]?.uploads, 1);

      // restart with same database: keys already exist and server has 100 pre-keys
      await _asUser(ana, relay: relay, db: db);
      expect(relay.keys[ana]?.uploads, 1);
      await db.close();
    });

    test('private message sealed (pre then msg, text empty), opened on other phone, kept across restart', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());

      // both sign in so both have keys on the relay
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);

      // Ana sends first message to Ben (PreKeySignalMessage)
      var anaPhone = await _asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'Hello Ben');
      await pumpEventQueue();

      expect(relay.sent, hasLength(1));
      final s1 = relay.sent[0];
      expect(s1['text'], '');
      expect((s1['cipher'] as Map)['t'], 'pre');

      // Ben receives it, opens it, and replies (advancing the ratchet)
      final m1 = wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1);
      var benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben']);

      await benPhone.chat.send('pm:$ana', 'Hi Ana');
      await pumpEventQueue();
      final sReply = relay.sent[1];
      final mReply = wireMessage(id: sReply['id'] as String, by: ben, room: pmAnaBen, ts: 1500, sentPayload: sReply);

      // Ana opens Ben's reply and sends a second message -> now a regular SignalMessage ('msg')
      anaPhone = await _asUser(ana, relay: relay, db: anaDb, pmMsgs: {ben: [m1, mReply]}, pms: [pmRel(ben)]);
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
      benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1, mReply, m2]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben', 'Hi Ana', 'Second message']);

      // Ben restarts: messages are already in E2eePlain, opened once without re-decrypting Signal
      benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1, mReply, m2]}, pms: [pmRel(ana)]);
      expect(benPhone.chat.messages('pm:$ana').map((m) => m.text), ['Hello Ben', 'Hi Ana', 'Second message']);

      await anaDb.close();
      await benDb.close();
    });

    test('attachment encrypted, SHA checked, decrypted on other phone', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);

      final anaPhone = await _asUser(ana, relay: relay, db: anaDb);
      final rawPhoto = Uint8List.fromList([10, 20, 30, 40, 50]);
      final photo = OcPickedPhoto(upload: OcUpload(bytes: rawPhoto, filename: 'p.jpg', contentType: 'image/jpeg'), width: 100, height: 80);
      await anaPhone.chat.sendPhoto('pm:$ben', photo, caption: 'pic');
      await pumpEventQueue();

      expect(relay.files, hasLength(1));
      final uploadedBytes = relay.files.values.single;
      expect(uploadedBytes, isNot(equals(rawPhoto)));

      final s1 = relay.sent.single;
      final m1 = wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1);
      final benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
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
      await _asUser(cam, relay: relay, db: camDb);
      final anaPhone2 = await _asUser(ana, relay: relay, db: anaDb);
      await anaPhone2.chat.sendPhoto('pm:$cam', photo);
      await pumpEventQueue();
      final sCam = relay.sent.last;
      final fileUrl = relay.files.keys.last;
      relay.files[fileUrl] = Uint8List.fromList([1, 2, 3, 4]); // tamper!
      final mCam = wireMessage(id: sCam['id'] as String, by: ana, room: 'pm:${ana}_$cam', ts: 2000, sentPayload: sCam);
      final camPhone = await _asUser(cam, relay: relay, db: camDb, pmMsgs: {ana: [mCam]}, pms: [pmRel(ana)]);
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

    test('a video and a document are sealed, wait to be opened, and open on the other phone', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);

      final anaPhone = await _asUser(ana, relay: relay, db: anaDb);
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
      final benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1, m2]}, pms: [pmRel(ana)]);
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
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);

      final attempts = <Map<String, Object?>>[];
      var failOnce = true;
      final anaPhone = await _asUser(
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

    test('edit re-seals the message and opens as updated text on other phone', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);

      final anaPhone = await _asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'before edit');
      await pumpEventQueue();

      final s1 = relay.sent.single;
      final sentMsg = ApiMessage.fromJson(wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1));
      anaPhone.live.emit({'type': 'msg', 'm': sentMsg.toJson()});
      await settled();
      await pumpEventQueue();

      // Ben opens original
      var benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [sentMsg.toJson()]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages('pm:$ana').single.text, 'before edit');

      // Ana edits (her phone again: what she sent is kept opened on it)
      final anaAgain = await _asUser(ana, relay: relay, db: anaDb, pmMsgs: {ben: [sentMsg.toJson()]}, pms: [pmRel(ben)]);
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
      benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [sentMsg.toJson()]}, pms: [pmRel(ana)]);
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
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final anaPhone = await _asUser(ana, relay: relay, db: anaDb);

      await anaPhone.chat.send('pm:$ben', 'plain hello');
      await pumpEventQueue();

      final s1 = relay.sent.single;
      expect(s1['text'], 'plain hello');
      expect(s1['cipher'], isNull);

      await anaDb.close();
    });

    test('group: sender key boxes, skm opened, message arriving before key waits and opens after inbox, member removed rotates key', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      final camDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);
      await _asUser(cam, relay: relay, db: camDb);

      final groupJson = secretGroup();

      // Ana sends to encrypted group
      var anaPhone = await _asUser(ana, relay: relay, db: anaDb, groups: [groupJson]);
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

      final benPhone = await _asUser(ben, relay: relay, db: benDb, groups: [groupJson], gMsgs: {groupId: [m1]});
      expect(benPhone.chat.messages(groupRoom).single.text, 'Opening this message…');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
      expect(benPhone.chat.messages(groupRoom).single.text, 'Opening this message…');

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
      anaPhone = await _asUser(ana, relay: relay, db: anaDb, groups: [groupJson]);
      await anaPhone.chat.send(groupRoom, 'After Cam left');
      await pumpEventQueue();

      expect(relay.inbox[ben], hasLength(1), reason: 'new sender key sent to remaining member Ben');
      expect(relay.inbox[cam] ?? [], isEmpty, reason: 'removed member Cam does not get new key');

      // Ben (his phone again) gets the new key from his boxes and opens the new message
      final s2 = relay.sent.last;
      expect((s2['cipher'] as Map)['t'], 'skm');
      final m2 = wireMessage(id: s2['id'] as String, by: ana, room: groupRoom, ts: 2000, sentPayload: s2);
      final benAgain = await _asUser(ben, relay: relay, db: benDb, groups: [groupJson], gMsgs: {groupId: [m1, m2]});
      benAgain.chat.messages(groupRoom);
      for (var i = 0; i < 20 && benAgain.chat.messages(groupRoom).last.text != 'After Cam left'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(benAgain.chat.messages(groupRoom).map((m) => m.text), ['Group hi!', 'After Cam left']);

      await anaDb.close();
      await benDb.close();
      await camDb.close();
    });

    test('security code is identical on both phones; keyChanged resets session and marks code changed', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);

      var anaPhone = await _asUser(ana, relay: relay, db: anaDb);
      final codeOnAna = await anaPhone.e2ee.securityCode(ben);
      var benPhone = await _asUser(ben, relay: relay, db: benDb);
      final codeOnBen = await benPhone.e2ee.securityCode(ana);

      expect(codeOnAna, isNotNull);
      expect(codeOnAna, equals(codeOnBen));
      expect(codeOnAna!.replaceAll(' ', ''), hasLength(60));

      // Ben signs in on a brand-new phone (new database -> new identity key)
      final benNewDb = OcDatabase(NativeDatabase.memory());
      relay.keys.remove(ben);
      await _asUser(ben, relay: relay, db: benNewDb);

      // Ana receives keyChanged
      anaPhone = await _asUser(ana, relay: relay, db: anaDb);
      await anaPhone.e2ee.keysChanged([ben]);
      expect(anaPhone.e2ee.codeChanged(ben), isTrue);

      // Ana can still send to Ben's new phone (new session established)
      await anaPhone.chat.send('pm:$ben', 'To new phone');
      await pumpEventQueue();
      final sNew = relay.sent.last;
      expect((sNew['cipher'] as Map)['t'], 'pre');

      final benNewPhone = await _asUser(ben, relay: relay, db: benNewDb, pmMsgs: {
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
      final relay = _FakeRelay();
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
      final benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [badMsg]}, pms: [pmRel(ana)]);
      benPhone.chat.messages('pm:$ana');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();

      expect(benPhone.chat.messages('pm:$ana').single.text, "This message can't be read on this phone.");
      await benDb.close();
    });

    test('report sends plain text of sealed message', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);

      final anaPhone = await _asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'offensive text');
      await pumpEventQueue();

      final s1 = relay.sent.single;
      final m1 = wireMessage(id: s1['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: s1);
      final benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana)]);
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

    test('forwarding a sealed message: the phone seals it again for the new chat, marked forwarded', () async {
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final benDb = OcDatabase(NativeDatabase.memory());
      final camDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ana, relay: relay, db: anaDb);
      await _asUser(ben, relay: relay, db: benDb);
      await _asUser(cam, relay: relay, db: camDb);

      final anaPhone = await _asUser(ana, relay: relay, db: anaDb);
      await anaPhone.chat.send('pm:$ben', 'Worth sharing');
      await pumpEventQueue();
      final m1 = wireMessage(id: relay.sent[0]['id'] as String, by: ana, room: pmAnaBen, ts: 1000, sentPayload: relay.sent[0]);

      // Ben opens it, then forwards it to Cam: the server isn't asked to copy it (it can't read it)
      final benPhone = await _asUser(ben, relay: relay, db: benDb, pmMsgs: {ana: [m1]}, pms: [pmRel(ana), pmRel(cam)]);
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
      final camPhone = await _asUser(cam, relay: relay, db: camDb, pmMsgs: {ben: [m2]}, pms: [pmRel(ben)]);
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
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory());
      final anaPhone = await _asUser(ana, relay: relay, db: anaDb);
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
      final relay = _FakeRelay();
      final anaDb = OcDatabase(NativeDatabase.memory()), benDb = OcDatabase(NativeDatabase.memory());
      await _asUser(ben, relay: relay, db: benDb);   // (ben's keys are on the server)
      Map<String, Object?>? posted;
      final story = <String, Object?>{};
      final anaPhone = await _asUser(ana, relay: relay, db: anaDb, pms: [pmRel(ben)], configure: (server) {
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
      await _asUser(ben, relay: relay, db: benDb, configure: (server) {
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
      final relay = _FakeRelay();
      final db = OcDatabase(NativeDatabase.memory());
      final now = DateTime.now().millisecondsSinceEpoch;
      await _asUser(ben, relay: relay, db: db, configure: (server) {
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

