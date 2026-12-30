import 'package:flutter/material.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/toast_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_items.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const pm = 'pm:$ben', stored = 'pm:${ana}_$ben', live = 'aaaaaaaaaaaaaaaaaaaaaaaa';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Map<String, Object?> msg(String id, String room, String? by, String text, int ts, [Map<String, Object?> extra = const {}]) =>
    {'id': id, 'by': by, 'text': text, 'ts': ts, 'room': room, 'reply': null, 'reactions': <String, Object?>{}, ...extra};

Future<FakeLive> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  return s.live;
}

/// every kind of message in one room: photo, voice, locked, expired, reply, reactions, forwarded, a goal, a failed one
Future<void> fill(FakeLive live) async {
  final base = DateTime.now().millisecondsSinceEpoch - 3600000;
  live.emit({'type': 'matches', 'matches': [
    {'id': live_, 'sport': 'football', 'league': 'Premier Division', 'home': 'Harbour City', 'away': 'Northgate', 'status': 'live', 'minute': 67, 'hs': 2, 'as': 1},
  ]});
  final items = [
    msg('p1', live_, ben, 'View from the gate', base, {'image': {'url': '/x.webp', 'w': 1600, 'h': 1200, 'thumb': 'data:image/png;base64,iVBORw0KGgo='}}),
    msg('v1', live_, ben, '', base + 1000, {'voice': {'url': '/v.m4a', 'dur': 12.0, 'peaks': [10, 50, 90, 40]}}),
    msg('l1', live_, ben, '', base + 2000, {'locked': {'kind': 'photo', 'why': 'group'}}),
    msg('x1', live_, ben, '', base + 3000, {'expired': 'voice'}),
    msg('e1', live_, null, '', base + 4000, {'ev': {'k': 'goal', 'min': 58, 'side': 'home', 'team': 'Harbour City', 'player': 'Dahl', 'score': [2, 1], 'key': 'g'}}),
    msg('r1', live_, ana, 'Told you', base + 5000, {'reply': {'id': 'p1', 'by': ben, 'text': 'View from the gate'}, 'reactions': {'fire': {ben: true, ana: true}}}),
    msg('f1', live_, ben, 'Forwarded one', base + 6000, {'fwd': true}),
  ];
  for (final m in items) {
    live.emit({'type': 'msg', 'm': m});
  }
  await settled();
}

const live_ = live;

void main() {
  test('tapping a quote lights the message it answers; one no longer there says so', () async {
    final l = await member();
    await fill(l);
    final m = ConversationViewModel(roomId: live);
    final reply = m.chat.messages(live).firstWhere((x) => x.id == 'r1');
    final opened = m.openQuote(reply);
    await pumpEventQueue();
    expect((m.flashId, m.jumps), ('p1', 1));
    await opened;
    expect(m.flashId, isNull, reason: 'lit for a moment only');
    final gone = ApiMessage.fromJson(msg('r2', live, ana, 'And this?', 0, {'reply': {'id': 'nope', 'by': ben, 'text': 'x'}}));
    await m.openQuote(gone);
    expect(m.note, t('chat.quoteGone'), reason: 'a line in the chat, not a toast');
    expect(locator<ToastService>().last, isNull);
    expect(m.jumps, 1);
  });

  test('items: days, a run of messages, the goal, "New messages" where unread starts', () async {
    final l = await member();
    await fill(l);
    final m = ConversationViewModel(roomId: live);
    await m.open();
    final items = m.items;
    expect(items.whereType<OcDayItem>(), isNotEmpty);
    expect(items.whereType<OcEventItem>(), hasLength(1));
    final msgs = items.whereType<OcMessageItem>().toList();
    expect(msgs.first.first, isTrue);
    expect(msgs[1].first, isFalse, reason: 'same person a second later: one run');
    expect(items.whereType<OcNewItem>(), hasLength(1));
    expect(m.reactions(msgs.firstWhere((x) => x.m.id == 'r1').m).single.count, 2);
    m.dispose();
  });

  test('menu: my message vs theirs; locked media cannot be forwarded', () async {
    final l = await member();
    await fill(l);
    final m = ConversationViewModel(roomId: live);
    ids(String id) => m.actions(locator<ChatService>().messages(live).firstWhere((x) => x.id == id)).map((a) => a.id).toList();
    expect(ids('r1'), containsAll(['reply', 'copy', 'delete']));
    expect(ids('r1'), isNot(contains('report')));
    expect(ids('f1'), containsAll(['reply', 'copy', 'report']));
    expect(ids('f1'), isNot(contains('delete')));
    expect(ids('l1'), isNot(contains('forward')));
  });

  test('subtitle: typing in a private chat, else online', () async {
    final l = await member();
    final m = ConversationViewModel(roomId: pm);
    l.emit({'type': 'peersDelta', 'set': [{'c': 'b', 'by': ben, 'presence': {'room': 'pm:$ana', 'typing': true, 'uid': ben}}], 'del': <String>[]});
    await settled();
    expect(m.subtitle.text, t('chat.typingShort'));
    l.emit({'type': 'peersDelta', 'set': [{'c': 'b', 'by': ben, 'presence': {'room': null, 'typing': false, 'uid': ben}}], 'del': <String>[]});
    await settled();
    expect(m.subtitle.text, t('chat.online'));
  });

  test('send checks the rules first: the text stays when refused', () async {
    await member();
    final m = ConversationViewModel(roomId: pm)..text.text = 'mail me at a@b.co';
    await m.send();
    expect(m.text.text, 'mail me at a@b.co');
    expect(locator<ChatService>().messages(pm).any((x) => x.text.contains('a@b.co')), isFalse);
  });

  testWidgets('the conversation draws every message kind in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late FakeLive l;
    await tester.runAsync(() async {
      l = await member();
    });
    await tester.runAsync(() => fill(l));
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final room in [live, pm, 'lounge', 'support']) {
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: ConversationView(roomId: room)),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$room $palette ${style.id}');
        }
      }
    }
    // the match room shows the score card, the goal, a photo and the reply quote
    await tester.pumpWidget(MaterialApp(home: const ConversationView(roomId: live)));
    await tester.pump();
    expect(find.byType(OcMatchHeader), findsOneWidget);
    expect(find.byType(OcEventRow), findsOneWidget);
    expect(find.byType(OcReplyQuote), findsOneWidget);
    expect(find.byType(OcComposer), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
