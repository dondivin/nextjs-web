import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/api/generated/api_client.g.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/db/oc_database.dart';
import 'package:oddsclub/services/db/oc_repositories.dart';
import 'package:oddsclub/services/api_service.dart';
import 'package:oddsclub/services/media_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/sync_service.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const pm = 'pm:$ben', stored = 'pm:${ana}_$ben';

Map<String, Object?> msg(String id, int ts, {String room = stored, String by = ben, String text = 'hi', String? clientId, int? up}) =>
    {'id': id, 'by': by, 'text': text, 'ts': ts, 'room': room, 'reply': null, 'reactions': <String, Object?>{}, 'clientId': ?clientId, 'up': ?up};

/// Ana signed in; the stream's hello (with [cursor]) arrives. [db]: the phone's database from before (a restart).
Future<({ChatService chat, FakeLive live, FakeServer server, OcDatabase db})> member({OcDatabase? db, int? cursor, Map<String, Object?>? hello, void Function(FakeServer)? server}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'}, db: db);
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  server?.call(s.server);
  final chat = locator<ChatService>()..attach();
  s.live.emit({...hello ?? fixture('hello_member.json'), 'cursor': ?cursor});
  await settled();
  await pumpEventQueue();
  return (chat: chat, live: s.live, server: s.server, db: locator<OcDatabase>());
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  group('the database', () {
    test('messages: kept by id, newest per room, older pages; a deleted one goes', () async {
      final db = OcDatabase(NativeDatabase.memory());
      final r = MessageRepository(db);
      await r.put([for (var i = 1; i <= 5; i++) ApiMessage.fromJson(msg('m$i', i * 10))]);
      await r.put([ApiMessage.fromJson(msg('m2', 20, text: 'changed')), ApiMessage.fromJson(msg('x', 1, room: 'lounge'))]);
      expect(await r.count(), 6);
      final recent = await r.recent(perRoom: 3);
      expect(recent[stored]!.map((m) => m.id), ['m3', 'm4', 'm5']);
      expect(recent['lounge']!.single.id, 'x');
      expect((await r.older(stored, 30)).map((m) => (m.id, m.text)), [('m1', 'hi'), ('m2', 'changed')]);
      await r.put([ApiMessage.fromJson({...msg('m5', 50), 'deleted': true})]);
      await r.put([ApiMessage.fromJson(msg('local-a1', 60))]);   // (mine on its way: not here)
      expect(await r.count(), 5);
      await db.close();
    });

    test('send queue: oldest first, waiting until due, refused, again, removed', () async {
      final db = OcDatabase(NativeDatabase.memory());
      final q = OutboxRepository(db);
      final local = ApiMessage.fromJson(msg('local-c1', 1, room: pm, by: ana, clientId: 'c1'));
      await q.add(opId: 'op-000001', clientId: 'c1', room: pm, kind: OcOutboxKind.text, payload: {'text': 'one', 'pmTo': ben}, local: local);
      await q.add(opId: 'op-000002', clientId: 'c2', room: pm, kind: OcOutboxKind.text, payload: {'text': 'two'}, local: local);
      expect((await q.due(0)).map((x) => x.clientId), ['c1', 'c2']);
      await q.missed('op-000001', failed: false, nextAt: 500, error: 'offline');
      expect((await q.due(100)).map((x) => x.clientId), ['c2']);
      expect(await q.nextDue(), 0);
      await q.missed('op-000002', failed: true, nextAt: 0, error: 'nope');
      expect(await q.nextDue(), 500);
      final two = (await q.byClientId('c2'))!;
      expect((two.failed, two.attempts, two.lastError, two.text), (true, 1, 'nope', 'two'));
      await q.again('c2');
      expect((await q.byClientId('c2'))!.failed, isFalse);
      await q.remove('c1');
      expect((await q.all()).map((x) => x.clientId), ['c2']);
      await expectLater(q.add(opId: 'op-000003', clientId: 'c2', room: pm, kind: OcOutboxKind.text, payload: const {}, local: local), throwsA(anything), reason: 'one row per message');
      await db.close();
    });

    test('sync position and owner', () async {
      final db = OcDatabase(NativeDatabase.memory());
      final s = SyncStateRepository(db);
      expect(await s.cursor(), isNull);
      await s.setCursor(42);
      await s.setOwner(ana);
      expect((await s.cursor(), await s.owner()), (42, ana));
      await db.wipe(all: false);
      expect(await s.cursor(), 42, reason: 'a server reset keeps the position and the queue');
      await db.wipe();
      expect(await s.owner(), isNull);
      await db.close();
    });
  });

  group('sending', () {
    test('every try of a message carries the same opId', () async {
      final x = await member();
      x.server.fail('/chat-api/send', 0, 'offline');
      await x.chat.send(pm, 'on the train');
      final m = x.chat.messages(pm).last;
      expect(x.chat.stateOf(m), OcSendState.pending, reason: 'no network: it waits (clock), no error');
      x.server.on('/chat-api/send', (_) => {'ok': true, 'id': 'srv9'});
      await locator<SyncService>().run();
      final tries = [for (final c in x.server.calls) if (c.$1 == '/chat-api/send') c.$2['opId']];
      expect(tries, hasLength(2));
      expect(tries.toSet(), hasLength(1));
      expect(x.chat.messages(pm).last.id, 'srv9');
      expect(x.chat.stateOf(x.chat.messages(pm).last), isNull);
      expect(await locator<SyncService>().outbox.all(), isEmpty);
    });

    test('a message sent offline survives a restart and goes when the app is back', () async {
      var x = await member();
      x.server.fail('/chat-api/send', 0, 'offline');
      await x.chat.send(pm, 'kept for later');
      final opId = (await locator<SyncService>().outbox.all()).single.opId;

      // the app is closed and opened again (same database), now with a network: it goes by itself
      x = await member(db: x.db, server: (s) => s.on('/chat-api/send', (_) => {'ok': true, 'id': 'srv10'}));
      expect(x.chat.messages(pm).where((m) => m.text == 'kept for later'), hasLength(1), reason: 'shown again from the send queue, once');
      final body = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/send').$2;
      expect((body['opId'], body['text'], body['pmTo']), (opId, 'kept for later', ben));
      expect(x.chat.messages(pm).last.id, 'srv10');
    });

    test('server busy (409) or down (5xx): it waits; refused (4xx): failed, with the error', () async {
      final x = await member();
      final sync = locator<SyncService>();
      x.server.fail('/chat-api/send', 409, 'busy');
      await x.chat.send('lounge', 'one');
      expect(x.chat.stateOf(x.chat.messages('lounge').last), OcSendState.pending);
      x.server.fail('/chat-api/send', 503, 'down');
      sync.now = () => DateTime.now().millisecondsSinceEpoch + 60000;
      await sync.run();
      expect(x.chat.stateOf(x.chat.messages('lounge').last), OcSendState.pending);
      x.server.fail('/chat-api/send', 403, 'not allowed');
      sync.now = () => DateTime.now().millisecondsSinceEpoch + 3600000;
      await sync.run();
      expect(x.chat.stateOf(x.chat.messages('lounge').last), OcSendState.failed);
      expect((await sync.outbox.all()).single.lastError, 'not allowed');
    });

    test('a newer message waits behind an older one still waiting (the order stays)', () async {
      final x = await member();
      x.server.fail('/chat-api/send', 0, 'offline');
      await x.chat.send(pm, 'first');
      final sent = <String>[];
      x.server.on('/chat-api/send', (b) => throw const OcError(status: 0));
      await x.chat.send(pm, 'second');
      expect(x.server.calls.where((c) => c.$1 == '/chat-api/send').map((c) => c.$2['text']), ['first', 'first'], reason: 'the older one is tried first; the newer one waits behind it');
      x.server.on('/chat-api/send', (b) {
        sent.add(b['text'] as String);
        return {'ok': true, 'id': 's${sent.length}'};
      });
      locator<SyncService>().now = () => DateTime.now().millisecondsSinceEpoch + 60000;
      await locator<SyncService>().run();
      expect(sent, ['first', 'second']);
    });

    test('a photo waits with its file and goes with it', () async {
      final x = await member();
      x.server.on('/chat-api/image', (_) => throw const OcError(status: 0));
      await x.chat.sendPhoto(pm, const OcPickedPhoto(upload: OcUploadFake.photo, width: 4, height: 3), caption: 'look');
      final q = (await locator<SyncService>().outbox.all()).single;
      expect((q.kind, q.file?.length, q.payload['filename']), (OcOutboxKind.photo, 3, 'p.jpg'));
      x.server.on('/chat-api/image', (b) => {'ok': true, 'id': 'img1', 'image': {'url': '/u/1.jpg', 'w': 4, 'h': 3}});
      locator<SyncService>().now = () => DateTime.now().millisecondsSinceEpoch + 60000;
      await locator<SyncService>().run();
      final body = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/image').$2;
      expect((body['text'], body['pmTo'], body['opId']), ('look', ben, q.opId));
      expect(x.chat.messages(pm).last.id, 'img1');
    });
  });

  group('videos and documents', () {
    test('a video waits with its file and its first frame, and goes with them', () async {
      final x = await member();
      x.server.on('/chat-api/video', (_) => throw const OcError(status: 0));
      final video = OcPickedVideo(
        upload: OcUpload(bytes: const [1, 2, 3, 4], filename: 'video.mp4', contentType: 'video/mp4'),
        thumb: OcUpload(bytes: const [9, 8], filename: 'thumb.jpg', contentType: 'image/jpeg'),
        width: 720,
        height: 1280,
        seconds: 12.4,
      );
      await x.chat.sendVideo(pm, video, caption: 'goal!');
      final shown = x.chat.messages(pm).last;
      expect((shown.video?.dur, shown.video?.w, shown.video?.size, shown.text), (12.4, 720, 4, 'goal!'));
      expect(shown.video?.thumb, startsWith('data:image/jpeg;base64,'));
      final q = (await locator<SyncService>().outbox.all()).single;
      expect((q.kind, q.file?.length, q.payload['filename']), (OcOutboxKind.video, 4, 'video.mp4'));
      x.server.on('/chat-api/video', (b) => {'ok': true, 'id': 'vid1'});
      locator<SyncService>().now = () => DateTime.now().millisecondsSinceEpoch + 60000;
      await locator<SyncService>().run();
      final body = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/video').$2;
      expect((body['text'], body['pmTo'], body['opId'], body['duration'], body['width'], body['height']), ('goal!', ben, q.opId, '12.4', '720', '1280'));
      expect(x.chat.messages(pm).last.id, 'vid1');
    });

    test('a document waits with its file and its name, and goes with them', () async {
      final x = await member();
      x.server.on('/chat-api/doc', (_) => throw const OcError(status: 0));
      final doc = OcPickedDoc(upload: OcUpload(bytes: const [5, 6, 7], filename: 'Report.pdf', contentType: 'application/pdf'), name: 'Report.pdf', mime: 'application/pdf');
      await x.chat.sendDocument(pm, doc);
      final shown = x.chat.messages(pm).last;
      expect((shown.doc?.name, shown.doc?.mime, shown.doc?.size), ('Report.pdf', 'application/pdf', 3));
      final q = (await locator<SyncService>().outbox.all()).single;
      expect((q.kind, q.file?.length, q.payload['name']), (OcOutboxKind.doc, 3, 'Report.pdf'));
      x.server.on('/chat-api/doc', (b) => {'ok': true, 'id': 'doc1'});
      locator<SyncService>().now = () => DateTime.now().millisecondsSinceEpoch + 60000;
      await locator<SyncService>().run();
      final body = x.server.calls.lastWhere((c) => c.$1 == '/chat-api/doc').$2;
      expect((body['name'], body['pmTo'], body['opId']), ('Report.pdf', ben, q.opId));
      expect(x.chat.messages(pm).last.id, 'doc1');
    });
  });

  group('forwarding a video or a document', () {
    test('this phone sends it on from its own copy (the server only copies text, pictures and voice)', () async {
      final x = await member();
      locator<ApiService>().download = (url, {watch}) async => Uint8List.fromList([4, 4, 4, 4]);
      x.server.on('/chat-api/video', (_) => throw const OcError(status: 0));
      final theirs = ApiMessage(
        id: 'v-1',
        by: ben,
        text: 'what a goal',
        ts: 5,
        room: pm,
        reactions: const {},
        video: ApiMessageVideo(url: '/api/chat-attachments/file/a.mp4', dur: 8, w: 320, h: 240, thumb: 'data:image/jpeg;base64,${base64Encode([1, 2])}', size: 4),
      );
      final r = await x.chat.forward(theirs, [pm]);
      expect(r.sent, 1);
      expect(x.server.calls.where((c) => c.$1 == '/chat-api/forward'), isEmpty, reason: 'the server cannot copy a video');
      final q = (await locator<SyncService>().outbox.all()).single;
      expect((q.kind, q.payload['seconds'], q.payload['w'], q.payload['fwd']), (OcOutboxKind.video, 8.0, 320, true));
      expect(q.file?.toList(), [4, 4, 4, 4]);
      expect(base64Decode(q.payload['thumbB64'] as String), [1, 2]);
    });

    test('the copy reaches the server marked forwarded (it shows "Forwarded")', () async {
      final x = await member();
      locator<ApiService>().download = (url, {watch}) async => Uint8List.fromList([4, 4, 4, 4]);
      x.server.on('/chat-api/doc', (_) => {'ok': true, 'id': 'doc9'});
      final doc = ApiMessage(id: 'd-2', by: ben, text: '', ts: 6, room: pm, reactions: const {}, doc: ApiMessageDoc(url: '/api/chat-attachments/file/b.pdf', name: 'b.pdf', mime: 'application/pdf', size: 4));
      await x.chat.forward(doc, [pm]);
      await locator<SyncService>().run();
      expect(x.server.calls.lastWhere((c) => c.$1 == '/chat-api/doc').$2['fwd'], 'true');
    });

    test('a file whose checksum does not match is not sent on', () async {
      final x = await member();
      locator<ApiService>().download = (url, {watch}) async => Uint8List.fromList([1, 2, 3]);
      final doc = ApiMessage(id: 'd-1', by: ben, text: '', ts: 6, room: pm, reactions: const {}, doc: ApiMessageDoc(url: '/api/chat-attachments/file/a.pdf', name: 'a.pdf', mime: 'application/pdf', sha256: 'f' * 64));
      await expectLater(x.chat.forward(doc, [pm]), throwsA(isA<OcError>()));
      expect(await locator<SyncService>().outbox.all(), isEmpty);
    });
  });

  group('changes to sent messages (react, edit)', () {
    test('offline: shown at once, wait in the queue, shown again after a restart, then sent with their opIds', () async {
      var x = await member(cursor: 100);
      final theirs = x.chat.messages(pm).firstWhere((m) => m.by == ben);
      final mine = x.chat.messages(pm).firstWhere((m) => m.by == ana);
      for (final p in ['/chat-api/react', '/chat-api/edit']) {
        x.server.fail(p, 0, 'offline');
      }
      await x.chat.react(theirs, 'fire');
      await x.chat.edit(mine, 'changed offline');
      expect(x.chat.messages(pm).firstWhere((m) => m.id == theirs.id).reactions['fire']?[ana], isTrue);
      expect(x.chat.messages(pm).firstWhere((m) => m.id == mine.id).text, 'changed offline');
      expect(await locator<SyncService>().outbox.all(), hasLength(2));

      // closed and opened again, still offline: the stream's hello has them as before, the queue shows the changes
      x = await member(db: x.db, server: (s) {
        for (final p in ['/chat-api/react', '/chat-api/edit']) {
          s.fail(p, 0, 'offline');
        }
      });
      expect(x.chat.messages(pm).firstWhere((m) => m.id == theirs.id).reactions['fire']?[ana], isTrue);
      expect(x.chat.messages(pm).firstWhere((m) => m.id == mine.id).text, 'changed offline');

      // back online
      final queued = await locator<SyncService>().outbox.all();
      x.server.on('/chat-api/react', (_) => {'ok': true});
      x.server.on('/chat-api/edit', (_) => {'ok': true, 'edited': 1});
      await locator<SyncService>().run();
      final sent = [for (final c in x.server.calls) if (c.$2['opId'] != null) (c.$1, c.$2['opId'])];
      expect(sent.sublist(sent.length - 2), [('/chat-api/react', queued[0].opId), ('/chat-api/edit', queued[1].opId)]);
      expect(await locator<SyncService>().outbox.all(), isEmpty);
    });

    test('refused: undone, out of the queue, the error thrown', () async {
      final x = await member();
      final mine = x.chat.messages(pm).firstWhere((m) => m.by == ana);
      x.server.fail('/chat-api/edit', 400, 'too late');
      await expectLater(x.chat.edit(mine, 'nope'), throwsA(isA<OcError>()));
      expect(x.chat.messages(pm).firstWhere((m) => m.id == mine.id).text, mine.text);
      expect(await locator<SyncService>().outbox.all(), isEmpty);
    });
  });

  group('deleting', () {
    test('for everyone: waits for the server; offline or refused, the message stays', () async {
      final x = await member(cursor: 100);
      final mine = x.chat.messages(pm).firstWhere((m) => m.by == ana);
      x.server.fail('/chat-api/remove', 0, 'offline');
      await expectLater(x.chat.remove(mine), throwsA(isA<OcError>()));
      expect(x.chat.messages(pm).any((m) => m.id == mine.id), isTrue);
      expect(await locator<SyncService>().outbox.all(), isEmpty, reason: 'not queued: it happens only with the server');
      x.server.fail('/chat-api/remove', 403, 'not yours');
      await expectLater(x.chat.remove(mine), throwsA(isA<OcError>()));
      expect(x.chat.messages(pm).any((m) => m.id == mine.id), isTrue);
      x.server.on('/chat-api/remove', (_) => {'ok': true});
      await x.chat.remove(mine);
      expect(x.server.calls.last.$2['opId'], isNotNull);
      expect(x.chat.messages(pm).any((m) => m.id == mine.id), isFalse);
      await pumpEventQueue();
      expect((await locator<SyncService>().messages.recent())[stored]!.any((m) => m.id == mine.id), isFalse);
    });

    test('for me: gone at once, no server call, and never back (stream, sync, hello, restart)', () async {
      var x = await member(cursor: 100);
      final theirs = x.chat.messages(pm).firstWhere((m) => m.by == ben);
      final calls = x.server.calls.length;
      await x.chat.hideForMe(theirs);
      expect(x.chat.messages(pm).any((m) => m.id == theirs.id), isFalse);
      expect(x.server.calls.length, calls, reason: 'this phone only');
      x.live.emit({'type': 'msg', 'm': {...theirs.toJson(), 'reactions': {'fire': {ben: true}}}});
      await settled();
      expect(x.chat.messages(pm).any((m) => m.id == theirs.id), isFalse, reason: 'a change from the stream');
      x.server.on('/chat-api/sync', (_) => {'ok': true, 'cursor': 101, 'more': false, 'messages': [theirs.toJson()]});
      await locator<SyncService>().run();
      expect(x.chat.messages(pm).any((m) => m.id == theirs.id), isFalse, reason: 'a sync page');
      x = await member(db: x.db);
      expect(x.chat.messages(pm).any((m) => m.id == theirs.id), isFalse, reason: 'a new start and hello');
    });

    test('the menu: delete for me on any message; for everyone on mine', () async {
      final x = await member();
      final chat = x.chat;
      final m = ConversationViewModel(roomId: pm);
      final mine = chat.messages(pm).firstWhere((e) => e.by == ana), theirs = chat.messages(pm).firstWhere((e) => e.by == ben);
      expect(m.actions(mine).map((a) => a.id), containsAll(['hide', 'delete']));
      expect(m.actions(theirs).map((a) => a.id), allOf(contains('hide'), isNot(contains('delete'))));
      FakeDialogs.of().answers.add(true);
      await m.act(theirs, 'hide');
      expect(chat.messages(pm).any((e) => e.id == theirs.id), isFalse);
      m.dispose();
    });
  });

  group('one message, many copies (same id)', () {
    test('an older copy never replaces a newer one, on screen or in the database', () async {
      final x = await member(cursor: 100);
      x.live.emit({'type': 'msg', 'm': msg('r1', 1797170000000, text: 'new text', up: 2000)});
      await settled();
      // a sync page built before that change arrives after it
      x.server.on('/chat-api/sync', (_) => {'ok': true, 'cursor': 101, 'more': false, 'messages': [msg('r1', 1797170000000, text: 'old text', up: 1000)]});
      await locator<SyncService>().run();
      expect(x.chat.messages(pm).where((m) => m.id == 'r1').map((m) => m.text), ['new text']);
      await pumpEventQueue();
      expect((await locator<SyncService>().messages.recent())[stored]!.where((m) => m.id == 'r1').map((m) => m.text), ['new text']);
      // a newer one does
      x.live.emit({'type': 'msg', 'm': msg('r1', 1797170000000, text: 'newest', up: 3000)});
      await settled();
      expect(x.chat.messages(pm).where((m) => m.id == 'r1').map((m) => m.text), ['newest']);
    });

    test('the same message from the stream, history and a retry shows once', () async {
      final x = await member(cursor: 100);
      final first = x.chat.messages(pm).first;
      x.live.emit({'type': 'msg', 'm': first.toJson()});
      await settled();
      x.server.on('/chat-api/history', (_) => {'ok': true, 'list': [first.toJson(), msg('o1', first.ts - 10)], 'more': false, 'profiles': <String, Object?>{}});
      await x.chat.loadOlder(pm);
      expect(x.chat.messages(pm).where((m) => m.id == first.id), hasLength(1));
      // my message: its server copy (same clientId) replaces the one shown, also when it comes twice
      x.server.on('/chat-api/send', (_) => {'ok': true, 'id': 'srv5'});
      await x.chat.send(pm, 'once');
      final cid = x.chat.messages(pm).last.clientId;
      for (var i = 0; i < 2; i++) {
        x.live.emit({'type': 'msg', 'm': msg('srv5', 1797170000009, by: ana, text: 'once', clientId: cid, up: 1)});
      }
      await settled();
      expect(x.chat.messages(pm).where((m) => m.text == 'once'), hasLength(1));
    });

    test('my reaction still on its way stays on top of a server copy without it', () async {
      final x = await member(cursor: 100);
      final theirs = x.chat.messages(pm).firstWhere((m) => m.by == ben);
      x.server.fail('/chat-api/react', 0, 'offline');
      await x.chat.react(theirs, 'fire');
      x.live.emit({'type': 'msg', 'm': {...theirs.toJson(), 'text': 'edited by Ben', 'up': 99999}});
      await settled();
      final now = x.chat.messages(pm).firstWhere((m) => m.id == theirs.id);
      expect((now.text, now.reactions['fire']?[ana]), ('edited by Ben', true));
    });
  });

  group('the database update (version 1 → 2)', () {
    test('keeps the messages, adds the change stamp and the deleted-for-me table', () async {
      final db = OcDatabase(NativeDatabase.memory(setup: (raw) {
        raw.execute('CREATE TABLE messages (id TEXT NOT NULL PRIMARY KEY, room TEXT NOT NULL, ts INTEGER NOT NULL, json TEXT NOT NULL)');
        raw.execute('CREATE TABLE outbox (op_id TEXT NOT NULL PRIMARY KEY, client_id TEXT NOT NULL UNIQUE, room TEXT NOT NULL, kind TEXT NOT NULL, payload TEXT NOT NULL, file BLOB NULL, local TEXT NOT NULL, state TEXT NOT NULL DEFAULT \'pending\', attempts INTEGER NOT NULL DEFAULT 0, next_at INTEGER NOT NULL DEFAULT 0, last_error TEXT NULL, created_at INTEGER NOT NULL)');
        raw.execute('CREATE TABLE profiles (id TEXT NOT NULL PRIMARY KEY, json TEXT NOT NULL)');
        raw.execute('CREATE TABLE key_values ("key" TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)');
        raw.execute("INSERT INTO messages VALUES ('v1', '$stored', 5, '${jsonEncode(msg('v1', 5))}')");
        raw.execute('PRAGMA user_version = 1');
      }));
      final r = MessageRepository(db);
      expect((await r.recent())[stored]!.single.id, 'v1');
      await r.put([ApiMessage.fromJson(msg('v1', 5, text: 'stamped', up: 10))]);
      await r.put([ApiMessage.fromJson(msg('v1', 5, text: 'older', up: 9))]);
      expect((await r.recent())[stored]!.single.text, 'stamped');
      await HiddenRepository(db).hide('v1', stored);
      expect(await HiddenRepository(db).ids(), {'v1'});
      expect(await r.count(), 0);
      await db.close();
    });
  });

  group('my settings (pins, archive, teams, folders, who can write to me, profile)', () {
    const settings = ['/chat-api/chat-prefs', '/chat-api/my-teams', '/chat-api/chat-folders', '/chat-api/pm-policy', '/chat-api/privacy', '/chat-api/profile'];

    test('offline: shown at once, kept across a restart, then sent in order with their opIds', () async {
      var x = await member(cursor: 100);
      for (final p in settings) {
        x.server.fail(p, 0, 'offline');
      }
      await x.chat.setPin(pm, true);
      await x.chat.setArchive('lounge', true);
      await x.chat.setMyTeams(['Northgate']);
      await x.chat.setMyTeams(['Northgate', 'Riverside']);   // (replaces the one still waiting)
      final folder = await x.chat.createFolder('Friends', room: pm);
      await x.chat.setPmPolicy(ApiMePmPolicy.nobody);
      await x.chat.setPrivacy(seen: ApiMeSeen.nobody);
      await x.chat.setPrivacy(receipts: false);   // (one call, with both)
      await x.chat.saveProfile(name: 'Ana Offline');
      void shown(ChatService c) {
        expect(c.pinned, [pm]);
        expect(c.archived, {'lounge'});
        expect(c.myTeams, ['Northgate', 'Riverside']);
        expect(c.folderOf(pm)?.id, folder);
        expect(c.pmPolicy, ApiMePmPolicy.nobody);
        expect(c.seenPolicy, ApiMeSeen.nobody);
        expect(c.readReceipts, isFalse);
        expect(c.realName(ana), 'Ana Offline');
      }

      shown(x.chat);
      expect(await locator<SyncService>().outbox.all(), hasLength(7), reason: 'the two team changes are one, and the two privacy changes');

      // closed and opened again, still offline: the stream's hello has the old values, the queue shows mine
      x = await member(db: x.db, server: (s) {
        for (final p in settings) {
          s.fail(p, 0, 'offline');
        }
      });
      shown(x.chat);

      // back online
      final queued = await locator<SyncService>().outbox.all();
      x.server.on('/chat-api/chat-prefs', (b) => {'ok': true, 'pinned': b['room'] == pm ? [pm] : [pm], 'archived': b['room'] == 'lounge' ? ['lounge'] : <String>[]});
      x.server.on('/chat-api/my-teams', (b) => {'ok': true, 'teams': b['teams']});
      x.server.on('/chat-api/chat-folders', (b) => {'ok': true, 'folders': b['folders']});
      x.server.on('/chat-api/pm-policy', (b) => {'ok': true, 'policy': b['policy']});
      x.server.on('/chat-api/privacy', (b) => {'ok': true, 'seen': b['seen'], 'readReceipts': b['readReceipts']});
      x.server.on('/chat-api/profile', (_) => {'ok': true});
      await locator<SyncService>().run();
      final sent = [for (final c in x.server.calls) if (settings.contains(c.$1)) (c.$1, c.$2['opId'])];
      expect(sent.sublist(sent.length - 7), [for (final q in queued) ('/chat-api/${q.call}', q.opId)]);
      expect(x.server.calls.where((c) => c.$1 == '/chat-api/my-teams').last.$2['teams'], ['Northgate', 'Riverside']);
      expect(await locator<SyncService>().outbox.all(), isEmpty);
      shown(x.chat);
    });

    test("refused: back as it was, the error thrown; the server's answer is kept", () async {
      final x = await member();
      x.server.fail('/chat-api/chat-prefs', 400, 'You can pin up to 5 chats');
      await expectLater(x.chat.setPin(pm, true), throwsA(isA<OcError>()));
      expect(x.chat.pinned, isEmpty);
      expect(await locator<SyncService>().outbox.all(), isEmpty);
      // the server's answer is the truth (here it also keeps an older pin)
      x.server.on('/chat-api/chat-prefs', (_) => {'ok': true, 'pinned': [pm, 'lounge'], 'archived': <String>[]});
      await x.chat.setPin(pm, true);
      expect(x.chat.pinned, [pm, 'lounge']);
      x.server.fail('/chat-api/profile', 400, 'Name too long');
      await expectLater(x.chat.saveProfile(name: 'X' * 80), throwsA(isA<OcError>()));
      expect(x.chat.realName(ana), 'Ana Test');
    });
  });

  group('the list kept on the phone', () {
    test('a start without network shows the kept list, with the lists sync changed since', () async {
      var x = await member(cursor: 100);
      x.server.on('/chat-api/sync', (_) => {'ok': true, 'cursor': 120, 'more': false, 'groups': <Object?>[], 'pms': <Object?>[]});
      await locator<SyncService>().run();
      // the app is closed and opened again with no network: no hello comes
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'}, db: x.db);
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      final chat = locator<ChatService>()..attach();
      await pumpEventQueue();
      expect((chat.ready, chat.fromKept, chat.uid), (true, true, ana));
      expect(chat.groups, isEmpty, reason: 'the groups sync sent');
      expect(chat.rooms.any((r) => r.kind == OcRoomKind.pm), isFalse, reason: 'the private chats sync sent');
      expect(chat.messages('lounge'), isNotEmpty);
      expect(s.server.paths, isNot(contains('/chat-api/send')));
    });
  });

  group('sync', () {
    test("hello's messages are kept; pages of changes come from the cursor, with the cursor", () async {
      final x = await member(cursor: 100);
      final sync = locator<SyncService>();
      expect(await sync.state.cursor(), 100);
      final have = x.chat.messages(pm).first;
      final asked = <Object?>[];
      x.server.on('/chat-api/sync', (b) {
        asked.add(b['cursor']);
        return b['cursor'] == 100
            ? {'ok': true, 'cursor': 150, 'more': true, 'messages': [msg('n1', 1797170000001, text: 'while away')], 'profiles': <String, Object?>{}}
            : {'ok': true, 'cursor': 160, 'more': false, 'deleted': [{'id': have.id, 'room': stored}], 'pms': <Object?>[]};
      });
      await sync.run();
      expect(asked, [100, 150]);
      expect(await sync.state.cursor(), 160);
      expect(x.chat.messages(pm).any((m) => m.text == 'while away'), isTrue);
      expect(x.chat.messages(pm).any((m) => m.id == have.id), isFalse, reason: 'deleted while away');
      expect(x.chat.relationOf(ben), isNot(OcRelation.chatting), reason: 'pms comes whole: the chat with Ben is gone');
      final kept = await sync.messages.recent();
      expect(kept[stored]!.any((m) => m.id == 'n1'), isTrue);
      expect(kept[stored]!.any((m) => m.id == have.id), isFalse);
    });

    test('a later hello keeps the older cursor (its changes are still to come)', () async {
      final x = await member(cursor: 100);
      x.live.emit({...fixture('hello_member.json'), 'cursor': 999});
      await settled();
      await pumpEventQueue();
      expect(await locator<SyncService>().state.cursor(), 100);
    });

    test('reset: the kept messages go, a new hello is asked, the new cursor is kept', () async {
      final x = await member(cursor: 100);
      x.server.on('/chat-api/sync', (_) => {'ok': true, 'cursor': 500, 'more': false, 'reset': true});
      await locator<SyncService>().run();
      expect(x.live.restarts, 1);
      expect(await locator<SyncService>().messages.count(), 0);
      expect(await locator<SyncService>().state.cursor(), 500);
    });

    test('offline start: the kept messages show; older ones come from the phone when offline', () async {
      var x = await member(cursor: 100);
      final first = x.chat.messages(pm).first;
      await locator<SyncService>().messages.put([ApiMessage.fromJson(msg('old1', first.ts - 5000, text: 'from before'))]);
      x.server.fail('/chat-api/history', 0, 'offline');
      expect(await x.chat.loadOlder(pm), isTrue);
      expect(x.chat.messages(pm).first.text, 'from before');
    });

    test('another account on this phone: the first one’s data is dropped', () async {
      final x = await member(cursor: 100);
      final sync = locator<SyncService>();
      await sync.outbox.add(opId: 'op-other-1', clientId: 'cx', room: pm, kind: OcOutboxKind.text, payload: const {'text': 'x'}, local: ApiMessage.fromJson(msg('local-cx', 1, room: pm, clientId: 'cx')));
      final other = {...fixture('hello_member.json'), 'uid': '6b1e9be452f3730f6bbe9c99'};
      x.live.emit(other);
      await settled();
      await pumpEventQueue();
      expect(await sync.state.owner(), '6b1e9be452f3730f6bbe9c99');
      expect(await sync.outbox.all(), isEmpty);
      expect(await sync.state.cursor(), isNull);
    });

    test('sign-out empties the database', () async {
      final x = await member(cursor: 100);
      expect(await locator<SyncService>().messages.count(), greaterThan(0));
      await x.chat.signedOut();
      expect(await locator<SyncService>().messages.count(), 0);
      expect(await locator<SyncService>().state.owner(), isNull);
    });
  });
}

/// a tiny photo (3 bytes)
abstract final class OcUploadFake {
  static const photo = OcUpload(bytes: [1, 2, 3], filename: 'p.jpg', contentType: 'image/jpeg');
}
