// TalkBie on more than one device: Ana's main phone and her tablet (number 2), and people who write to her. What each
// device can read, what a dishonest server can't do, and that what I do on one is the same on the other.
import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/backup_service.dart';
import 'package:oddsclub/services/db/oc_database.dart';
import 'package:oddsclub/services/devices_service.dart';
import 'package:oddsclub/services/e2ee/oc_linked.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/room_marks_service.dart';
import 'package:oddsclub/services/db/oc_repositories.dart';
import 'package:stacked_services/stacked_services.dart';

import '../helpers/oc_phones.dart';
import '../helpers/oc_test_services.dart';

Future<void> soon([int ms = 40]) async {
  await Future<void>.delayed(Duration(milliseconds: ms));
  await pumpEventQueue();
}

String tr(String key) => locator<ConfigService>().t(key);

/// what [room] says, once it's opened
/// ([stays]: a line that can't be read yet is right)
Future<List<String>> texts(OcTestPhone p, String room, {bool stays = false}) async {
  final opening = tr('e2ee.opening');
  p.chat.messages(room);
  await until(() => p.chat.messages(room).isNotEmpty && (stays || p.chat.messages(room).every((m) => m.text != opening)));
  await soon(60);
  return [for (final m in p.chat.messages(room)) m.text];
}

/// the phones of a test, each over its own database
class Phones {
  final relay = FakeRelay();
  final dbs = <String, OcDatabase>{};

  Future<OcTestPhone> on(String who, {int n = 1, List<Map<String, Object?>> pm = const [], String? other, List<Map<String, Object?>>? group, void Function(FakeServer)? configure}) => asUser(
        who,
        n: n,
        relay: relay,
        db: dbs.putIfAbsent('$who.$n', () => OcDatabase(NativeDatabase.memory())),
        pmMsgs: other == null ? const {} : {other: pm},
        pms: other == null ? const [] : [pmRel(other)],
        groups: group == null ? const [] : [secretGroup()],
        gMsgs: group == null ? const {} : {groupId: group},
        configure: configure,
      );

  /// the tablet makes its keys, then the main phone compares the code and approves
  Future<void> link(String who, {int n = 2}) async {
    final t = await on(who, n: n);
    expect(t.e2ee.unapproved, isTrue);
    final there = await t.e2ee.linkCode();
    final main = await on(who);
    final d = asked(who, n);
    expect(await main.e2ee.linkCode(n: n, identityKey: d.identityKey), there);
    await locator<DevicesService>().approve(d);
    await soon();
  }

  /// sent, and taken by the server
  Future<void> say(OcTestPhone from, String room, String text) async {
    final before = relay.sent.length;
    await from.chat.send(room, text);
    await until(() => relay.sent.length > before);
  }

  /// boxes between my devices: [n] have been sent since they were last cleared
  Future<void> owns(int n) => until(() => relay.own.length >= n);

  ApiOtherDevice asked(String who, int n) => ApiOtherDevice(id: 'dev-$n', name: 'Android tablet', n: n, waiting: true, identityKey: relay.keys['$who.$n']!.identityKey);

  Map<String, Object?> msg(int i, {required String by, String room = pmAnaBen, int? ts}) =>
      wireMessage(id: relay.sent[i]['id'] as String, by: by, room: room, ts: ts ?? 1000 + i, sentPayload: relay.sent[i]);

  Future<void> close() async {
    for (final d in dbs.values) {
      await d.close();
    }
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Phones p;
  setUp(() => p = Phones());
  tearDown(() => p.close());

  Map<String, Object?> copies(int i) => ((p.relay.sent[i]['cipher'] as Map)['to'] as Map).cast<String, Object?>();

  group('the code and the signature', () {
    List<int> key() => generateIdentityKeyPair().getPublicKey().serialize();

    test('30 digits; another key, person or number gives another code', () {
      final a = key(), b = key(), c = key();
      String code({String uid = ana, int n = 2, List<int>? main, List<int>? linked}) => OcLinked.code(uid: uid, n: n, main: main ?? a, linked: linked ?? b);
      expect(code(), matches(RegExp(r'^(\d{5} ){5}\d{5}$')));
      expect(code(), code());
      expect({code(), code(linked: c), code(main: c), code(n: 3), code(uid: ben), code(main: b, linked: a)}, hasLength(6));
    });

    test('a signature counts for that device, number and person only', () {
      final main = generateIdentityKeyPair(), other = generateIdentityKeyPair(), linked = key();
      final sig = OcLinked.sign(main, uid: ana, n: 2, linked: linked);
      bool ok({IdentityKeyPair? by, String? s, String uid = ana, int n = 2, List<int>? k}) => OcLinked.signedBy((by ?? main).getPublicKey(), s ?? sig, uid: uid, n: n, linked: k ?? linked);
      expect(ok(), isTrue);
      expect([ok(by: other), ok(uid: ben), ok(n: 3), ok(k: key()), ok(s: 'AAAA'), ok(s: '?')], everyElement(isFalse));
      expect(OcLinked.signedBy(main.getPublicKey(), null, uid: ana, n: 2, linked: linked), isFalse);
    });
  });

  group('private chats', () {
    test('both devices read what comes in, and what the other one wrote; an answer from either reaches Ben', () async {
      await p.on(ben);
      await p.on(ana);
      await p.link(ana);
      var b = await p.on(ben, other: ana);
      await p.say(b, 'pm:$ana', 'Hello Ana');
      expect(copies(0).keys, ['$ana.2']);

      var tab = await p.on(ana, n: 2, other: ben, pm: [p.msg(0, by: ben)]);
      expect((tab.e2ee.number, tab.e2ee.unapproved), (2, false));
      expect(tab.e2ee.others, {1});
      expect(await texts(tab, 'pm:$ben'), ['Hello Ana']);
      await p.say(tab, 'pm:$ben', 'From the tablet');
      expect(copies(1).keys, ['$ana.1']);

      final main = await p.on(ana, other: ben, pm: [p.msg(0, by: ben), p.msg(1, by: ana)]);
      expect(await texts(main, 'pm:$ben'), ['Hello Ana', 'From the tablet']);
      await p.say(main, 'pm:$ben', 'From the phone');

      final all = [p.msg(0, by: ben), p.msg(1, by: ana), p.msg(2, by: ana)];
      b = await p.on(ben, other: ana, pm: all);
      expect(await texts(b, 'pm:$ana'), ['Hello Ana', 'From the tablet', 'From the phone']);
      expect(b.e2ee.codeChanged(ana), isFalse, reason: 'another device is no new security code');
      tab = await p.on(ana, n: 2, other: ben, pm: all);
      expect(await texts(tab, 'pm:$ben'), ['Hello Ana', 'From the tablet', 'From the phone']);
    });

    test('the security code of a chat is the same on every device', () async {
      await p.on(ben);
      await p.on(ana);
      await p.link(ana);
      final codes = <String?>{
        await (await p.on(ana, other: ben)).e2ee.securityCode(ben),
        await (await p.on(ana, n: 2, other: ben)).e2ee.securityCode(ben),
        await (await p.on(ben, other: ana)).e2ee.securityCode(ana),
      };
      expect(codes, hasLength(1));
      expect(codes.single, isNotNull);
    });

    test('Ana links a tablet while Ben has the chat open: his message is sealed again, and sent once', () async {
      await p.on(ben);
      await p.on(ana);
      await p.link(ana);
      final row = p.relay.keys.remove('$ana.2')!;
      final b = await p.on(ben, other: ana);
      await p.say(b, 'pm:$ana', 'one');
      expect(copies(0), isEmpty);
      p.relay.keys['$ana.2'] = row;   // (approved now; Ben's phone hasn't heard of it)
      await p.say(b, 'pm:$ana', 'two');
      expect(p.relay.sent, hasLength(2));
      expect(copies(1).keys, ['$ana.2']);
      expect(b.server.paths.where((x) => x == '/chat-api/send'), hasLength(3), reason: 'one, two refused, two again');
      final tab = await p.on(ana, n: 2, other: ben, pm: [p.msg(1, by: ben)]);
      expect(await texts(tab, 'pm:$ben'), ['two']);
      expect(await texts(await p.on(ana, other: ben, pm: [p.msg(0, by: ben), p.msg(1, by: ben)]), 'pm:$ben'), ['one', 'two']);
    });

    test('an edit reaches every device', () async {
      await p.on(ben);
      await p.on(ana);
      await p.link(ana);
      final main = await p.on(ana, other: ben);
      await p.say(main, 'pm:$ben', 'Row E');
      final now = DateTime.now().millisecondsSinceEpoch, sent = p.msg(0, by: ana, ts: now);
      main.live.emit({'type': 'msg', 'm': sent});
      await soon();
      final m = main.chat.messages('pm:$ben').single;
      await main.chat.edit(m, 'Row F');
      await soon(100);
      expect(p.relay.edits, hasLength(1));
      final edited = {...sent, 'cipher': {...(p.relay.edits.single['cipher'] as Map).cast<String, Object?>(), 'n': 1}, 'edited': now + 5};
      expect(await texts(await p.on(ana, n: 2, other: ben, pm: [edited]), 'pm:$ben'), ['Row F']);
      expect(await texts(await p.on(ben, other: ana, pm: [edited]), 'pm:$ana'), ['Row F']);
    });
  });

  group('an app that knows no linked devices', () {
    /// Ben's message as such an app sends it: for Ana's main phone alone
    Future<Map<String, Object?>> old() async {
      await p.on(ben);
      await p.on(ana);
      await p.link(ana);
      final row = p.relay.keys.remove('$ana.2')!;
      final b = await p.on(ben, other: ana);
      await p.say(b, 'pm:$ana', 'From an old app');
      p.relay.keys['$ana.2'] = row;
      final m = p.msg(0, by: ben);
      (m['cipher'] as Map).remove('to');
      return m;
    }

    test('the tablet gets a copy from the main phone', () async {
      final m = await old();
      final tab = await p.on(ana, n: 2, other: ben, pm: [m]);
      expect(await texts(tab, 'pm:$ben', stays: true), [tr('e2ee.opening')]);
      await until(() => p.relay.own.contains('$ana.2>$ana'));
      expect(p.relay.own, contains('$ana.2>$ana'));
      final main = await p.on(ana, other: ben, pm: [m]);
      expect(await texts(main, 'pm:$ben'), ['From an old app']);
      await soon(100);
      final again = await p.on(ana, n: 2, other: ben, pm: [m]);
      expect(await texts(again, 'pm:$ben'), ['From an old app']);
    });

    test('still asked after signing out and in again (the same running app)', () async {
      final m = await old();
      p.relay.own.clear();
      final tab = await p.on(ana, n: 2, other: ben, pm: [m]);
      tab.chat.messages('pm:$ben');
      await soon(20);
      expect(p.relay.own, isEmpty, reason: 'about to ask');
      tab.e2ee.stop();
      await tab.e2ee.start(uid: ana, staff: false);
      await texts(tab, 'pm:$ben', stays: true);
      await p.owns(1);
      expect(p.relay.own, ['$ana.2>$ana']);
    });

    test('when no device has it, the line says so', () async {
      final m = await old();
      final tab = await p.on(ana, n: 2, other: ben, pm: [m]);
      p.relay.own.clear();
      await texts(tab, 'pm:$ben', stays: true);
      await p.owns(1);
      final main = await p.on(ana, other: ben, pm: [m]);
      await main.chat.hideForMe(main.chat.messages('pm:$ben').single);
      await soon(100);
      expect(p.relay.inbox['$ana.2'], isNotEmpty);
      // (what it had answered is lost on the way: asked again, it has the message no more)
      p.relay.inbox['$ana.2']!.clear();
      p.relay.own.clear();
      await texts(await p.on(ana, n: 2, other: ben, pm: [m]), 'pm:$ben', stays: true);
      await p.owns(1);
      await p.on(ana, other: ben);
      await p.owns(2);
      final last = await p.on(ana, n: 2, other: ben, pm: [m]);
      expect(await texts(last, 'pm:$ben'), [tr('e2ee.cantRead')]);
    });
  });

  group('encrypted groups', () {
    test('every device of every member reads; a removed one reads nothing new', () async {
      await p.on(ben);
      await p.on(cam);
      await p.on(ana);
      await p.link(ana);
      var b = await p.on(ben, group: []);
      await p.say(b, groupRoom, 'Hello all');
      final one = p.msg(0, by: ben, room: groupRoom);
      var tab = await p.on(ana, n: 2, group: [one]);
      expect(await texts(tab, groupRoom), ['Hello all']);
      await p.say(tab, groupRoom, 'Tablet here');
      final two = p.msg(1, by: ana, room: groupRoom);
      final main = await p.on(ana, group: [one, two]);
      expect(await texts(main, groupRoom), ['Hello all', 'Tablet here']);
      await p.say(main, groupRoom, 'Phone here');
      final three = p.msg(2, by: ana, room: groupRoom);
      expect(await texts(await p.on(cam, group: [one, two, three]), groupRoom), ['Hello all', 'Tablet here', 'Phone here']);
      expect(await texts(await p.on(ana, n: 2, group: [one, two, three]), groupRoom), ['Hello all', 'Tablet here', 'Phone here']);

      // the tablet is lost and removed: Ben's next message has a new key, which it doesn't get
      final row = p.relay.keys.remove('$ana.2')!;
      b = await p.on(ben, group: [one, two, three]);
      await texts(b, groupRoom);
      await p.say(b, groupRoom, 'Without the tablet');
      final four = p.msg(3, by: ben, room: groupRoom);
      expect(await texts(await p.on(ana, group: [one, two, three, four]), groupRoom), ['Hello all', 'Tablet here', 'Phone here', 'Without the tablet']);
      p.relay.keys['$ana.2'] = row;
      tab = await p.on(ana, n: 2, group: [one, two, three, four]);
      expect((await texts(tab, groupRoom, stays: true)).last, tr('e2ee.opening'));
    });
  });

  test('an encrypted story opens on every device of a viewer, and on my own others', () async {
    await p.on(ben);
    await p.on(ben, n: 2);
    await p.link(ben);
    await p.on(ana);
    await p.link(ana);
    final main = await p.on(ana, other: ben);
    expect(await main.e2ee.sendStoryKeys('story1', [ben], '{"k":"x"}'), 1, reason: 'one person');
    for (final (who, n) in [(ben, 1), (ben, 2), (ana, 2)]) {
      await p.on(who, n: n);
      await soon();
      expect(await KeptAnswerRepository().read('storyKeys:story1'), '{"k":"x"}', reason: '$who.$n');
    }
  });

  group('a dishonest server', () {
    test('a device it adds by itself gets no copy, and nothing from it is believed', () async {
      await p.on(ben);
      await p.on(ana);
      // the server makes a "device" of Ana's: real keys, but no signature of her main phone
      final fake = await p.on(ana, n: 2);
      p.relay.keys['$ana.2']!.linkSig = base64Encode(List.filled(64, 7));
      expect(fake.e2ee.unapproved, isTrue);
      var b = await p.on(ben, other: ana);
      await b.chat.send('pm:$ana', 'Only for Ana').timeout(const Duration(seconds: 2), onTimeout: () {});
      await soon();
      expect(p.relay.sent, isEmpty, reason: 'the server asks for a copy for that device: it gets none, nor the message');

      // it writes to Ben in Ana's name
      p.relay.keys['$ana.2']!.linkSig = base64Encode(List.filled(64, 7));
      final f = await p.on(ana, n: 2, other: ben);
      await p.say(f, 'pm:$ben', 'It is me, Ana');
      final m = p.msg(p.relay.sent.length - 1, by: ana);
      b = await p.on(ben, other: ana, pm: [m]);
      expect(await texts(b, 'pm:$ana', stays: true), [tr('e2ee.cantRead'), 'Only for Ana'], reason: 'his own still waits to be sent');
    });

    test('keys swapped on the way give two different codes', () async {
      await p.on(ana);
      final tab = await p.on(ana, n: 2);
      final there = await tab.e2ee.linkCode();
      final main = await p.on(ana);
      final other = base64Encode(generateIdentityKeyPair().getPublicKey().serialize());
      expect(await main.e2ee.linkCode(n: 2, identityKey: other), isNot(there));
    });
  });

  group('linking', () {
    test('the page shows on the main phone once; the tablet gets the chats from before', () async {
      await p.on(ben);
      await p.on(ana);
      var b = await p.on(ben, other: ana);
      await p.say(b, 'pm:$ana', 'Long ago');
      final m = p.msg(0, by: ben);
      expect(await texts(await p.on(ana, other: ben, pm: [m]), 'pm:$ben'), ['Long ago']);

      await p.on(ana, n: 2);
      final main = await p.on(ana, other: ben, pm: [m]);
      final nav = (locator<NavigationService>() as FakeNavigation);
      main.live.emit({'type': 'deviceLink', 'id': 'dev-2', 'device': {'name': 'Android tablet', 'platform': 'android'}});
      main.live.emit({'type': 'deviceLink', 'id': 'dev-2', 'device': {'name': 'Android tablet', 'platform': 'android'}});
      await soon();
      expect(nav.log.where((x) => x == 'push ${Routes.linkApproveView}'), hasLength(1));
      await locator<DevicesService>().approve(p.asked(ana, 2));
      await p.owns(1);
      await soon(60);
      expect(p.relay.own, ['$ana>$ana.2'], reason: 'where the chats are');
      expect(p.relay.files, hasLength(1));
      expect(utf8.decode(p.relay.files.values.single, allowMalformed: true), isNot(contains('Long ago')), reason: 'sealed');

      final tab = await p.on(ana, n: 2, other: ben, pm: [m]);
      await soon(150);
      expect(await texts(tab, 'pm:$ben'), ['Long ago']);
      expect(p.relay.own, hasLength(1), reason: 'nothing had to be asked for');
      expect(locator<BackupService>().on, isFalse, reason: 'the main phone makes the backups');
      expect(await locator<BackupService>().safeToLeave(), isTrue);
    });

    test('approved while it waits: "bringing your chats", then open', () async {
      await p.on(ana);
      await p.on(ana, n: 2);
      final sig = await () async {
        final main = await p.on(ana);
        final d = p.asked(ana, 2);
        await main.e2ee.approve(id: d.id, n: 2, identityKey: d.identityKey!);
        final s = p.relay.keys['$ana.2']!.linkSig!;
        p.relay.keys['$ana.2']!.linkSig = null;
        return s;
      }();
      final tab = await p.on(ana, n: 2);
      final devices = locator<DevicesService>();
      expect(await devices.waitsHere(), isTrue, reason: 'the app opens on the waiting page');
      expect(devices.linking, OcLinking.waiting);
      p.relay.keys['$ana.2']!.linkSig = sig;
      tab.live.emit({'type': 'devicesChanged', 'uid': ana});
      await soon();
      expect(devices.linking, OcLinking.bringing);
      devices.brought();
      expect(devices.linking, OcLinking.no);
      expect(await devices.waitsHere(), isFalse);
    });

    test('before it is approved nothing is sealed or sent from there', () async {
      await p.on(ben);
      await p.on(ana);
      final tab = await p.on(ana, n: 2, other: ben);
      await tab.chat.send('pm:$ben', 'Too early').timeout(const Duration(milliseconds: 300), onTimeout: () {});
      expect(p.relay.sent, isEmpty);
    });
  });

  group('the same on all my devices', () {
    test('read, unread, deleted, cleared and saved go to the other one, sealed, and only once', () async {
      DevicesService.tellAfter = const Duration(milliseconds: 30);
      await p.on(ben);
      await p.on(ana);
      await p.link(ana);
      final b = await p.on(ben, other: ana);
      for (final x in ['one', 'two', 'three']) {
        await p.say(b, 'pm:$ana', x);
      }
      await soon();
      final all = [for (var i = 0; i < 3; i++) p.msg(i, by: ben)];
      final room = 'pm:$ben';
      final tab = await p.on(ana, n: 2, other: ben, pm: all);
      expect(await texts(tab, room), ['one', 'two', 'three']);
      p.relay.own.clear();

      final main = await p.on(ana, other: ben, pm: all);
      expect(await texts(main, room), ['one', 'two', 'three']);
      final m = main.chat.messages(room);
      await main.chat.markSeen(room);
      await main.chat.hideForMe(m[0]);
      await main.chat.setSaved(room, m[1], true);
      await main.chat.markUnread(room);
      await p.owns(1);
      await soon(100);
      expect(p.relay.own, ['$ana>$ana.2'], reason: 'one box for all of it');
      expect(p.relay.inbox['$ana.2']!.last['body'], isNot(contains('one')));

      final again = await p.on(ana, n: 2, other: ben, pm: all);
      await soon(100);
      expect(await texts(again, room), ['two', 'three']);
      expect([for (final x in again.chat.saved) x.message.text], ['two']);
      expect(locator<RoomMarksService>().isUnread(room), isTrue);
      await soon(100);
      expect(p.relay.own, hasLength(1), reason: 'not told back');

      await again.chat.clearChat(room);
      await p.owns(2);
      final there = await p.on(ana, other: ben, pm: all);
      await until(() => there.chat.messages(room).isEmpty);
      await soon(100);
      expect(there.chat.messages(room), isEmpty);
    });

    test('done offline: told when the server is back', () async {
      DevicesService.tellAfter = const Duration(milliseconds: 30);
      await p.on(ben);
      await p.on(ana);
      await p.link(ana);
      final b = await p.on(ben, other: ana);
      await p.say(b, 'pm:$ana', 'one');
      p.relay.own.clear();
      final main = await p.on(ana, other: ben, pm: [p.msg(0, by: ben)]);
      await texts(main, 'pm:$ben');
      main.server.fail('/chat-api/inbox-send', 0, 'offline');
      await main.chat.markSeen('pm:$ben');
      await soon(120);
      expect(p.relay.own, isEmpty);
      // the app is opened again, online
      final again = await p.on(ana, other: ben, pm: [p.msg(0, by: ben)], configure: (s) => s.on('/chat-api/sync', (_) => {'cursor': 9, 'more': false}));
      await again.sync.state.setCursor(8);
      await again.sync.pull();
      await p.owns(1);
      expect(p.relay.own, ['$ana>$ana.2']);
    });

    test('with one phone nothing is told, and no extra call is made', () async {
      await p.on(ben);
      final main = await p.on(ana, other: ben);
      final before = main.server.calls.length;
      await main.chat.markUnread('pm:$ben');
      await soon(100);
      expect(main.server.calls.length, before);
      expect(main.server.paths, isNot(contains('/chat-api/keys-devices')));
    });
  });
}
