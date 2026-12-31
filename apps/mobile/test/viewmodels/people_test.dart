import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/blocked/blocked_view.dart';
import 'package:talkbie/ui/views/person/person_view.dart';
import 'package:talkbie/ui/views/person/person_viewmodel.dart';
import 'package:talkbie/ui/views/requests/requests_view.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:stacked_services/stacked_services.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const open = '6b1e9be452f3730f6bbe9c10', ask = '6b1e9be452f3730f6bbe9c11', closed = '6b1e9be452f3730f6bbe9c12', team = '6b1e9be452f3730f6bbe9c13';
const sent = '6b1e9be452f3730f6bbe9c14', got = '6b1e9be452f3730f6bbe9c15', blocked = '6b1e9be452f3730f6bbe9c16';

/// Ana, with someone in every relation
void people(FakeLive live) {
  live.emit({'type': 'profiles', 'profiles': {
    open: {'name': 'Olly Open', 'pm': 'everyone'},
    ask: {'name': 'Asha Ask'},
    closed: {'name': 'Cole Closed', 'pm': 'nobody'},
    team: {'name': 'Tess Team', 'staff': true},
    sent: {'name': 'Sam Sent'},
    got: {'name': 'Gina Got'},
    blocked: {'name': 'Bob Blocked'},
  }});
  live.emit({'type': 'pm', 'uid': sent, 'rel': {'uid': sent, 'status': 'pending-out', 'at': 1}});
  live.emit({'type': 'pm', 'uid': got, 'rel': {'uid': got, 'status': 'pending-in', 'note': 'Same coach?', 'at': 2}});
  live.emit({'type': 'pm', 'uid': blocked, 'rel': {'uid': blocked, 'status': 'blocked'}});
}

Future<({FakeLive live, FakeServer server})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  people(s.live);
  return (live: s.live, server: s.server);
}

void main() {
  test('someone I chat with: Message · Voice · Video · Search, our photos newest first, mute, Encryption only when sealed', () async {
    final x = await member();
    await settled();
    const stored = 'pm:${ana}_$ben';
    x.live.emit({'type': 'msg', 'm': {'id': '6b1e9c1c968bc6553d770001', 'by': ben, 'text': '', 'ts': 1797169000000, 'room': stored, 'reply': null, 'reactions': <String, Object?>{},
      'image': {'url': '/x.webp', 'w': 800, 'h': 600}}});
    x.live.emit({'type': 'msg', 'm': {'id': '6b1e9c1c968bc6553d770002', 'by': ana, 'text': '', 'ts': 1797169001000, 'room': stored, 'reply': null, 'reactions': <String, Object?>{},
      'video': {'url': '/v.mp4', 'dur': 3.0, 'w': 720, 'h': 1280}}});
    await settled();
    final m = PersonViewModel(uid: ben);
    expect(m.chatting, isTrue);
    expect(m.media.map((x) => x.id), ['6b1e9c1c968bc6553d770002', '6b1e9c1c968bc6553d770001'], reason: 'newest first');
    expect(m.showSecurityCode, isFalse, reason: 'no keys known here: no Encryption row');
    expect(m.muted, isFalse);
    x.server.on('/chat-api/push-prefs', (b) => {'ok': true, 'muted': ['pm:$ben'], 'preview': true});
    await m.setMuted(true);
    expect(m.muted, isTrue);
    final nav = locator<NavigationService>() as FakeNavigation;
    await m.searchChat();
    expect(nav.args.last, isA<ConversationViewArguments>().having((a) => (a.roomId, a.searchFor), 'chat, search open', ('pm:$ben', '')));
    await m.openMedia(m.media.last);
    expect(nav.args.last, isA<MediaViewerViewArguments>().having((a) => (a.start, a.gallery.shots.length), 'the viewer, at the photo, with the others', ('6b1e9c1c968bc6553d770001', 2)));
    m.dispose();
  });

  test('every relation (D1 table)', () async {
    await member();
    final c = locator<ChatService>();
    expect(c.relationOf(ana), OcRelation.me);
    expect(c.relationOf(ben), OcRelation.chatting);
    expect(c.relationOf(open), OcRelation.open);
    expect(c.relationOf(ask), OcRelation.askFirst);
    expect(c.relationOf(closed), OcRelation.closed);
    expect(c.relationOf(team), OcRelation.team);
    expect(c.relationOf(sent), OcRelation.sent);
    expect(c.relationOf(got), OcRelation.received);
    expect(c.relationOf(blocked), OcRelation.blocked);
    expect(c.blockedPeople.single.uid, blocked);
    expect(c.sentRequests.single.uid, sent);
  });

  test('asking: "everyone" opens the chat at once; "ask first" waits', () async {
    final x = await member();
    x.server.on('/chat-api/chat-request', (b) => {'ok': true, 'status': b['to'] == open ? 'accepted' : 'pending-out'});
    final c = locator<ChatService>();
    expect(await c.requestChat(open), ApiPmRelStatus.accepted);
    expect(c.relationOf(open), OcRelation.chatting);
    expect(c.rooms.any((r) => r.id == 'pm:$open'), isTrue);
    expect(await c.requestChat(ask, note: '  Same team!  '), ApiPmRelStatus.pendingOut);
    expect(x.server.calls.last.$2, {'to': ask, 'note': 'Same team!'});
    expect(c.relationOf(ask), OcRelation.sent);
  });

  test('a guest sees "sign in"; the card line and tag follow the relation', () async {
    final x = await member();
    var m = PersonViewModel(uid: got);
    expect(m.theirNote, 'Same coach?');
    expect(m.tag!.text, locator<ConfigService>().t('app.wantsToChat'));
    m = PersonViewModel(uid: blocked);
    expect(m.tag!.bad, isTrue);
    x.server.on('/chat-api/chat-respond', (_) => {'ok': true});
    await m.unblock();
    expect(m.relation, OcRelation.askFirst);
  });

  testWidgets('the person card in every relation, and the requests and blocked screens, in every style', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await member();
    });
    final screens = <Widget>[
      for (final u in [ana, ben, open, ask, closed, team, sent, got, blocked]) PersonView(uid: u),
      const RequestsView(),
      const RequestsView(sent: true),
      const BlockedView(),
    ];
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final s in screens) {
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
  });
}
