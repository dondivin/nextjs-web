import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/last_seen/last_seen_view.dart';
import 'package:oddsclub/ui/views/person/person_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const club = '6b1e9be452f3730f6bbe9d01', group = 'g:$club';
const pm = 'pm:$ben', stored = 'pm:${ana}_$ben';
String t(String k) => locator<ConfigService>().t(k);

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  s.server
    ..on('/chat-api/receipt', (_) => {'ok': true})
    ..on('/chat-api/presence', (_) => {'ok': true})
    ..on('/chat-api/privacy', (b) => {'ok': true, 'seen': b['seen'], 'readReceipts': b['readReceipts']});
  locator<ChatService>().attach();
  s.live.emit({
    ...fixture('hello_member.json'),
    'groups': [
      {
        'id': club, 'name': 'Club', 'description': '', 'rules': '', 'kind': 'group', 'join': 'invite', 'members': 3, 'status': 'member', 'canRead': true, 'canPost': true,
        'isAdmin': false, 'isOwner': false, 'owned': true, 'vis': 'hidden', 'preview': false, 'forward': true, 'questions': <Object?>[], 'answered': true,
        'media': {'view': 'all', 'save': true},
      },
    ],
  });
  await settled();
  return s;
}

void main() {
  test('read receipts off: a private chat says "delivered", a group still says "read"', () async {
    final s = await member();
    final chat = locator<ChatService>();
    var ts = DateTime.now().millisecondsSinceEpoch;
    Future<List<(Object?, Object?)>> readBoth() async {
      ts += 1000;
      s.live.emit({'type': 'msg', 'm': {'id': '6b1e9c1c968bc6553d74${ts % 10000}'.padRight(24, 'a'), 'by': ben, 'text': 'hi', 'ts': ts, 'room': stored, 'reply': null, 'reactions': <String, Object?>{}, 'up': ts}});
      s.live.emit({'type': 'msg', 'm': {'id': '6b1e9c1c968bc6553d75${ts % 10000}'.padRight(24, 'b'), 'by': ben, 'text': 'hi', 'ts': ts, 'room': group, 'reply': null, 'reactions': <String, Object?>{}, 'up': ts}});
      await settled();
      final from = s.server.calls.length;
      await chat.markRead(pm);
      await chat.markRead(group);
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      return [
        for (final c in s.server.calls.skip(from).where((c) => c.$1 == '/chat-api/receipt'))
          for (final i in (c.$2['items']! as List).cast<Map<String, Object?>>()) (i['room'], i['kind']),
      ];
    }

    expect(await readBoth(), containsAll([(pm, 'read'), (group, 'read')]));
    await chat.setPrivacy(receipts: false);
    final off = await readBoth();
    expect(off, contains((pm, 'delivered')));
    expect(off, isNot(contains((pm, 'read'))));
    expect(off, contains((group, 'read')));
  });

  test('hiding mine hides theirs at once, in the chat and on their page', () async {
    final s = await member();
    final chat = locator<ChatService>();
    final at = DateTime.now().millisecondsSinceEpoch - 3600000;
    s.live.emit({'type': 'pm', 'uid': ben, 'rel': {'uid': ben, 'status': 'accepted', 'id': '6b1e9c1c968bc6553d7415ff', 'at': at - 1000, 'lastSeen': at}});
    await settled();
    expect(chat.lastSeenOf(ben), at);
    final person = PersonViewModel(uid: ben), room = ConversationViewModel(roomId: pm);
    expect(person.presence, isNotEmpty);
    final shown = room.subtitle.text;
    expect(shown, isNotEmpty);
    await chat.setPrivacy(seen: ApiMeSeen.nobody);
    expect(chat.lastSeenOf(ben), isNull);
    expect(person.presence, isEmpty);
    expect(room.subtitle.text, isNot(shown));
    room.dispose();
  });

  test('refused by the server: the old choice comes back', () async {
    final s = await member();
    final chat = locator<ChatService>();
    s.server.fail('/chat-api/privacy', 400, 'No');
    await expectLater(chat.setPrivacy(seen: ApiMeSeen.contacts, receipts: false), throwsA(isA<OcError>()));
    expect(chat.seenPolicy, ApiMeSeen.everyone);
    expect(chat.readReceipts, isTrue);
  });

  testWidgets('the page: a tap picks, the switch turns receipts off', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late FakeServer server;
    await tester.runAsync(() async => server = (await member()).server);
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const LastSeenView()));
    await tester.pump();
    Future<Map<String, Object?>> tap(String key) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(t(key)));
        await settled();
      });
      await tester.pump();
      return server.calls.lastWhere((c) => c.$1 == '/chat-api/privacy').$2;
    }

    expect(await tap('app.lastSeen.contacts'), containsPair('seen', 'contacts'));
    final sent = await tap('app.readReceipts');
    expect(sent, containsPair('readReceipts', false));
    expect(sent, containsPair('seen', 'contacts'));
    expect(locator<ChatService>().readReceipts, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
