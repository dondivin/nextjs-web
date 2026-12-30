// Polls: making one, voting (at once, offline, refused), and who chose what.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/models/poll.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/sync_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/poll_new/poll_new_view.dart';
import 'package:oddsclub/ui/views/poll_votes/poll_votes_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9bf3', id = '6b1e9c1c968bc6553d7415aa', pm = 'pm:$ben';

Map<String, Object?> wire(Map<String, String> votes, {bool multi = false, int up = 1}) => {
      'id': id, 'by': ben, 'text': 'Who wins?', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'pm:${me}_$ben', 'reply': null, 'reactions': <String, Object?>{}, 'up': up,
      'poll': {'options': ['Home', 'Draw', 'Away'], if (multi) 'multi': true, 'votes': votes},
    };

typedef Phone = ({FakeServer server, FakeNavigation nav, FakeLive live, ChatService chat, String Function(String, [Map<String, Object>]) t});

Future<Phone> phone() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  final chat = locator<ChatService>()..attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence', 'poll-vote']) {
    s.server.on('/chat-api/$p', (_) => {'ok': true});
  }
  return (server: s.server, nav: s.nav, live: s.live, chat: chat, t: locator<ConfigService>().t);
}

void main() {
  List<Map<String, Object?>> calls(FakeServer s, String p) => [for (final c in s.calls) if (c.$1 == '/chat-api/$p') c.$2];
  ApiMessage poll(Phone x) => x.chat.messages(pm).firstWhere((m) => m.id == id);
  void arrives(Phone x, Map<String, String> votes, {bool multi = false, int up = 1}) => x.live.emit({'type': 'msg', 'm': wire(votes, multi: multi, up: up)});

  group('counting', () {
    ApiMessage m(Map<String, String> votes, {bool multi = false}) => ApiMessage.fromJson(wire(votes, multi: multi));
    test('per answer and per person; what makes no sense is left out', () {
      final p = OcPoll.of(m({me: '0', ben: '2', cleo: '7', 'x': 'zzz', 'y': '0,1'}))!;
      expect([p.voters, p.people], [[[me], <String>[], [ben]], 2]);
      expect(OcPoll.of(m({me: '0,2', ben: '2'}, multi: true))!.voters, [[me], <String>[], [me, ben]]);
    });
    test('a tap: chosen, moved, taken back', () {
      final one = OcPoll.of(m({me: '0'}))!, many = OcPoll.of(m({me: '0'}, multi: true))!;
      expect([one.tapped(me, 1), one.tapped(me, 0), one.tapped(ben, 2)], [{1}, <int>{}, {2}]);
      expect([many.tapped(me, 1), many.tapped(me, 0)], [{0, 1}, <int>{}]);
    });
    test('without answers it is only its question', () => expect(OcPoll.of(ApiMessage.fromJson({...wire({}), 'poll': {'votes': <String, Object?>{}}})), isNull));
  });

  group('voting', () {
    test('it counts at once and goes to the server; the others keep theirs', () async {
      final x = await phone();
      arrives(x, {ben: '1'});
      await settled();
      final m = ConversationViewModel(roomId: pm);
      await m.votePoll(poll(x), OcPoll.of(poll(x))!, 0);
      expect(OcPoll.of(poll(x))!.voters, [[me], [ben], <String>[]]);
      expect([calls(x.server, 'poll-vote').single['id'], calls(x.server, 'poll-vote').single['choice']], [id, [0]]);
      await m.votePoll(poll(x), OcPoll.of(poll(x))!, 0);
      expect(OcPoll.of(poll(x))!.voters.first, isEmpty);
      expect(calls(x.server, 'poll-vote').last['choice'], isEmpty);
      m.dispose();
    });

    test('offline it waits, and stays shown when others vote meanwhile', () async {
      final x = await phone();
      arrives(x, {});
      await settled();
      x.server.fail('/chat-api/poll-vote', 0, 'offline');
      await x.chat.vote(id, {2});
      arrives(x, {ben: '0'}, up: 5);
      await settled();
      expect(OcPoll.of(poll(x))!.voters, [[ben], <String>[], [me]]);
      expect(await locator<SyncService>().outbox.all(), hasLength(1));
    });

    test('refused: mine goes back to what it was, a vote that came meanwhile stays', () async {
      final x = await phone();
      arrives(x, {me: '1'});
      await settled();
      x.server.on('/chat-api/poll-vote', (_) {
        arrives(x, {me: '1', ben: '0'}, up: 9);
        throw OcError(status: 403, message: 'no');
      });
      final m = ConversationViewModel(roomId: pm);
      await m.votePoll(poll(x), OcPoll.of(poll(x))!, 2);
      await settled();
      expect(OcPoll.of(poll(x))!.voters, [[ben], [me], <String>[]]);
      m.dispose();
    });
  });

  group('making one', () {
    test('the page: a field for the next answer, the same answer twice refused, what it gives back', () async {
      final x = await phone();
      final m = PollNewViewModel(room: pm);
      expect((m.options.length, m.canSend), (2, false));
      m.question.text = ' Who wins? ';
      m.options[0].text = 'Home';
      m.options[1].text = 'home ';
      m.typed();
      expect((m.options.length, m.canSend), (3, true));
      m.send();
      expect(m.refusal, x.t('poll.err.same'));
      m.options[1].text = 'Call +257 79 123 456';
      m.typed();
      expect(m.refusal, isNull);
      m.send();
      expect(m.refusal, x.t('rule.phones'), reason: 'the chat rules hold for answers too');
      m.options[1].text = 'Away  team';
      m.typed();
      for (var i = 2; i < 12; i++) {
        m.options[i].text = 'o$i';
        m.typed();
      }
      expect(m.options, hasLength(12), reason: 'no thirteenth');
      m.send();
      expect(x.nav.log.last, startsWith('back'));
      m.dispose();
    });

    test('from the attach menu: it shows at once, a poll on the way, then sent', () async {
      final x = await phone();
      (locator<MenuService>() as FakeMenus).next = 'poll';
      const OcNewPoll r = (question: 'Who wins?', options: ['Home', 'Away'], multi: true);
      x.nav.results[Routes.pollNewView] = r;
      x.server.on('/chat-api/send', (_) => {'id': id});
      final m = ConversationViewModel(roomId: pm);
      await m.attach();
      final sent = x.chat.messages(pm).last, body = calls(x.server, 'send').single;
      expect([sent.text, OcPoll.of(sent)!.options, OcPoll.of(sent)!.multi], ['Who wins?', ['Home', 'Away'], true]);
      expect([body['text'], body['poll']], ['Who wins?', {'options': ['Home', 'Away'], 'multi': true}]);
      expect(x.chat.messagePreview(sent), 'Poll: Who wins?');
      m.dispose();
    });

    test('where: private chats, not the lounge or the help chat for a member; and it is not edited, forwarded or saved', () async {
      final x = await phone();
      expect((x.chat.canPoll(pm), x.chat.canPoll('lounge'), x.chat.canPoll('support')), (true, false, false));
      arrives(x, {});
      await settled();
      final m = ConversationViewModel(roomId: pm);
      final can = m.actions(poll(x)).map((a) => a.id);
      expect(can, containsAll(['reply', 'pin']));
      for (final no in ['edit', 'forward', 'save']) {
        expect(can, isNot(contains(no)));
      }
      m.dispose();
    });
  });

  testWidgets('the card: tap an answer; the votes page names who chose what', (tester) async {
    late Phone x;
    await tester.runAsync(() async {
      x = await phone();
      arrives(x, {ben: '1'});
      await settled();
    });
    int? tapped;
    var votes = 0;
    Widget app(Widget w) => MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat), home: w);
    await tester.pumpWidget(app(Scaffold(
      body: OcBubble(
        mine: false, time: '20:14',
        foot: OcBubbleAction(key: const Key('poll-votes'), label: '1 vote', onTap: () => votes++),
        media: OcPollCard(
        question: 'Who wins?', hint: 'Choose one', people: 1, onPick: (i) => tapped = i,
        rows: const [(label: 'Home', count: 0, mine: false, semantics: 'Home, 0 of 1 votes'), (label: 'Draw', count: 1, mine: true, semantics: 'Draw, 1 of 1 votes')],
        ),
      ),
    )));
    await tester.tap(find.byKey(const Key('poll-pick-0')));
    await tester.tap(find.byKey(const Key('poll-votes')));
    expect((tapped, votes), (0, 1));
    expect(find.bySemanticsLabel('Draw, 1 of 1 votes'), findsOneWidget);
    await tester.pumpWidget(app(const PollVotesView(messageId: id)));
    await tester.pump();
    expect(find.byKey(const Key('voter-1-$ben')), findsOneWidget);
    expect(find.text('Ben Test'), findsOneWidget);
    expect(find.text(x.t('poll.none')), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });
}
