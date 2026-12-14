import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/team_inbox/team_inbox_view.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Future<({FakeServer server, FakeLive live})> team() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Team Test', OcStorageKeys.team: '1'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_team.json'));
  s.server.on('/chat-api/thread', (b) => {'ok': true, 'profiles': <String, Object?>{}, 'list': [
        {'id': 'd1', 'by': ana, 'text': 'Hello team, I need help', 'ts': 1797168156269, 'room': 'dm:$ana', 'reply': null, 'reactions': <String, Object?>{}},
      ]});
  s.server.on('/chat-api/mute', (_) => {'ok': true});
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  return (server: s.server, live: s.live);
}

void main() {
  test('waiting help chats: the member wrote last; an answer from the team clears it', () async {
    final x = await team();
    final chat = locator<ChatService>();
    expect(chat.waitingThreads, [ana]);
    x.live.emit({'type': 'thread', 'uid': ana, 'info': {'lastTs': 1797168999000, 'lastText': 'On it', 'lastBy': chat.uid, 'lastSeen': 0}, 'profiles': <String, Object?>{}});
    expect(chat.waitingThreads, isEmpty);
  });

  test('opening a help chat loads it once; mute / unmute; report counts', () async {
    final x = await team();
    final chat = locator<ChatService>();
    final m = ConversationViewModel(roomId: 'sup:$ana');
    await m.open();
    expect(chat.messages('sup:$ana').single.text, 'Hello team, I need help');
    expect(m.hint, t('app.replyAs', {'name': locator<ConfigService>().config!.agentName!}));
    await chat.loadThread(ana);
    expect(x.server.calls.where((c) => c.$1 == '/chat-api/thread'), hasLength(1));
    final msg = chat.messages('sup:$ana').single;
    expect(m.actions(msg).map((a) => a.id), containsAll(['mute', 'delete']));
    await chat.muteMember(ana, true);
    expect(chat.isMuted(ana), isTrue);
    expect(m.actions(msg).map((a) => a.id), contains('unmute'));
    x.live.emit({'type': 'reports', 'counts': {'d1': 3}});
    expect(m.reportsOf(msg), 3);
    m.dispose();
  });

  testWidgets('team inbox and a help chat build in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await team();
      await locator<ChatService>().loadThread(ana);
    });
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final s in [const TeamInboxView(), const ConversationView(roomId: 'sup:$ana')]) {
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: s),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${s.runtimeType} $palette ${style.id}');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
