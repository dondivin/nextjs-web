// Several people's phones over one server, for the tests of encryption and of linked devices. Each "phone" is the app started
// for one member (and device) over its own database; the services are global (one locator), so a phone is used only until the
// next one starts, like an app restart: the database (keys, sessions, opened messages) carries over. [FakeRelay] is the
// server for all of them: it keeps uploaded keys, hands out bundles (one pre-key each), relays boxes, and records what was
// sent. It has the server's rules about devices: only approved ones count, and a private message needs a copy for each.
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/api_service.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/db/oc_database.dart';
import 'package:oddsclub/services/devices_service.dart';
import 'package:oddsclub/services/e2ee_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/sync_service.dart';

import 'oc_test_services.dart';

const ana = 'aaaaaaaaaaaaaaaaaaaaaaa1', ben = 'bbbbbbbbbbbbbbbbbbbbbbb2', cam = 'ccccccccccccccccccccccc3';
const pmAnaBen = 'pm:${ana}_$ben';
const groupId = 'dddddddddddddddddddddd44';
const groupRoom = 'g:$groupId';

class FakeKeys {
  String? identityKey;
  int? registrationId;
  Map<String, Object?>? signedPreKey;
  final preKeys = <Map<String, Object?>>[];
  int uploads = 0;

  /// a linked device: the main phone's signature (null: not approved yet)
  String? linkSig;
}

/// The server, shared by every phone of a test.
class FakeRelay {
  final keys = <String, FakeKeys>{};
  final sent = <Map<String, Object?>>[];
  final edits = <Map<String, Object?>>[];
  final reports = <Map<String, Object?>>[];
  final inbox = <String, List<Map<String, Object?>>>{};
  final files = <String, Uint8List>{};
  var groupMembers = [ana, ben, cam];
  int _n = 0;

  String nextMsgId() => '6c${(++_n).toRadixString(16).padLeft(22, '0')}';

  /// a device's row, by `<uid>` (the main phone) or `<uid>.<n>`
  static String at(String uid, int n) => n == 1 ? uid : '$uid.$n';
  static (String, int) of(String at) => at.contains('.') ? (at.split('.').first, int.parse(at.split('.').last)) : (at, 1);
  bool counts(String at) => keys[at]?.identityKey != null && (of(at).$2 == 1 || keys[at]!.linkSig != null);

  /// boxes between two devices of one person: `from>to`
  final own = <String>[];

  /// the calls of [me]'s phone ([n]: of that device)
  void serve(FakeServer server, String me, {int n = 1}) {
    final here = at(me, n);
    server.on('/chat-api/keys-devices', (b) => {
          'devices': [
            for (final e in keys.entries)
              if (counts(e.key) && e.key != here && (b['uids'] as List).contains(of(e.key).$1)) {'uid': of(e.key).$1, 'n': of(e.key).$2, 'identityKey': e.value.identityKey, 'linkSig': ?e.value.linkSig},
          ],
        });
    server.on('/chat-api/device-approve', (b) {
      final row = keys[at(me, int.parse('${b['id']}'.split('-').last))]!;
      if (row.identityKey != b['identityKey']) throw const OcError(status: 409, message: 'gone');
      row.linkSig = b['sig'] as String;
      return <String, Object?>{};
    });
    server.on('/chat-api/keys-upload', (b) {
      final k = keys.putIfAbsent(here, FakeKeys.new);
      k.uploads++;
      final id = b['identityKey'] as String?;
      if (id != null && id != k.identityKey) k.preKeys.clear();   // a new identity: the old pre-keys go
      if (id != null) k.identityKey = id;
      if (b['registrationId'] != null) k.registrationId = b['registrationId'] as int;
      if (b['signedPreKey'] != null) k.signedPreKey = (b['signedPreKey'] as Map).cast<String, Object?>();
      k.preKeys.addAll([for (final p in (b['preKeys'] as List? ?? const [])) (p as Map).cast<String, Object?>()]);
      return _count(here);
    });
    server.on('/chat-api/keys-count', (_) => _count(here));
    server.on('/chat-api/keys-get', (b) {
      final want = [?b['uid'] as String?, ...?(b['uids'] as List?)?.cast<String>(), for (final d in b['devices'] as List? ?? const []) at(of(d as String).$1, of(d).$2)];
      final bundles = <Object?>[], missing = <String>[];
      for (final u in want) {
        final k = keys[u];
        if (k == null || k.identityKey == null) {
          missing.add(of(u).$1);
          continue;
        }
        bundles.add({
          'uid': of(u).$1,
          'n': of(u).$2,
          'linkSig': ?k.linkSig,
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
      final box = {'id': 'box-${++_n}', 'from': me, 'n': n, 'kind': b['kind'], 'room': b['room'], 'body': b['body'], 'at': DateTime.now().millisecondsSinceEpoch};
      final to = at(b['to'] as String, (b['n'] as int?) ?? 1);
      if (!counts(to)) throw const OcError(status: 404, message: 'no such device');
      if (b['kind'] == 'own') own.add('$here>$to');
      (inbox[to] ??= []).add(box);
      return {'id': box['id']};
    });
    server.on('/chat-api/inbox', (_) => {'items': List.of(inbox[here] ?? const []), 'more': false});
    server.on('/chat-api/inbox-ack', (b) {
      final ids = (b['ids'] as List).toSet();
      inbox[here]?.removeWhere((x) => ids.contains(x['id']));
      return {'removed': ids.length};
    });
    // (as the server: a copy for each linked device of theirs and other device of mine, or 409; it adds who sealed it)
    Map<String, Object?> sealed(Map<String, Object?> b, String? pmTo) {
      final c = (b['cipher'] as Map?)?.cast<String, Object?>();
      if (c == null) return b;
      if (c['to'] != null && pmTo != null) {
        final must = {for (final x in keys.keys) if (counts(x) && x != here && (of(x).$1 == me || (of(x).$1 == pmTo && of(x).$2 > 1))) '${of(x).$1}.${of(x).$2}'};
        if (must.any((x) => !(c['to'] as Map).containsKey(x))) throw const OcError(status: 409, message: 'another device');
      }
      return {...b, 'cipher': {...c, 'n': n}};
    }

    server.on('/chat-api/send', (b) {
      // (the server's limit, CIPHER_MAX in apps/api/src/chat/e2ee.ts: 96 KB for a sealed message)
      final cipher = b['cipher'] as Map?;
      for (final x in [cipher?['b'], for (final c in (cipher?['to'] as Map? ?? const {}).values) (c as Map)['b']]) {
        if (x is String && x.length > 96 * 1024) throw const OcError(status: 400, message: 'This encrypted message is damaged. Try again.');
      }
      final x = sealed(b, b['pmTo'] as String?), id = nextMsgId();
      sent.add({...x, 'id': id});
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

  Map<String, Object?> _count(String here) {
    final k = keys[here];
    return {'others': keys.keys.where((x) => x != here && of(x).$1 == of(here).$1 && counts(x)).length, 'n': of(here).$2, 'waiting': of(here).$2 > 1 && k?.linkSig == null, 'identity': k?.identityKey != null, 'preKeys': k?.preKeys.length ?? 0, 'signedPreKeyId': k?.signedPreKey?['keyId'], 'max': 200};
  }
}

/// One member's phone, started (keys ready, boxes taken).
class OcTestPhone {
  OcTestPhone(this.server, this.live);
  final FakeServer server;
  final FakeLive live;
  ChatService get chat => locator<ChatService>();
  E2eeService get e2ee => locator<E2eeService>();
  SyncService get sync => locator<SyncService>();
}

/// Start the app as [me] over [db], with a `hello` holding these chats; [configure] may replace calls.
Future<OcTestPhone> asUser(
  String me, {
  required FakeRelay relay,
  required OcDatabase db,
  int n = 1,
  Map<String, List<Map<String, Object?>>> pmMsgs = const {},
  List<Map<String, Object?>> pms = const [],
  List<Map<String, Object?>> groups = const [],
  Map<String, List<Map<String, Object?>>> gMsgs = const {},
  void Function(FakeServer server)? configure,
}) async {
  // (the phone before this one is closed: what it still had to do doesn't run on this one)
  if (locator.isRegistered<E2eeService>()) {
    locator<E2eeService>().stop();
    locator<DevicesService>().reset();
  }
  final s = await setUpServices(secrets: {OcStorageKeys.token: 'tok-$me', OcStorageKeys.name: me}, db: db);
  relay.serve(s.server, me, n: n);
  locator<ApiService>().download = (url, {watch}) async => relay.files[url] ?? (throw OcError(status: 404, message: 'no file', path: url));
  locator<ApiService>().downloadMine = (url, {size = 0}) async => relay.files[url] ?? (throw OcError(status: 404, message: 'no file', path: url));
  configure?.call(s.server);
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  locator<DevicesService>().attach();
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
  return OcTestPhone(s.server, s.live);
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
  Map<String, Object?>? reply,
}) =>
    {
      'id': id,
      'by': by,
      'text': sentPayload['text'] ?? '',
      'ts': ts,
      'room': room,
      'reply': reply,
      'reactions': <String, Object?>{},
      if (sentPayload['cipher'] != null) 'cipher': sentPayload['cipher'],
      if (sentPayload['clientId'] != null) 'clientId': sentPayload['clientId'],
      'up': ?up,
    };

/// Waits until [ready] (at most 6 s: a busy computer is slow), then lets what follows run.
Future<void> until(bool Function() ready) async {
  for (var i = 0; i < 300 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await pumpEventQueue();
  }
  await pumpEventQueue();
}

OcDatabase memoryDb() => OcDatabase(NativeDatabase.memory());
