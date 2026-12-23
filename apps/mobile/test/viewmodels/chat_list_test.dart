import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/api_service.dart';
import 'package:oddsclub/ui/views/requests/requests_viewmodel.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const cleo = '6b1e9be452f3730f6bbe9c00', hari = '6b1e9be452f3730f6bbe9c01', lena = '6b1e9be452f3730f6bbe9c02';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Future<FakeLive> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  return s.live;
}

Map<String, Object?> request(String uid, String name, int at) =>
    {'type': 'pm', 'uid': uid, 'rel': {'uid': uid, 'status': 'pending-in', 'at': at}, 'profiles': {uid: {'name': name}}};

void main() {
  test('requests card text: one, two, more', () async {
    final live = await member();
    final m = ChatListViewModel();
    live.emit(request(cleo, 'Cleo', 3));
    await settled();
    expect(m.requestsTitle, t('app.requests1'));
    expect(m.requestsWho, t('app.requestsWho1', {'name': 'Cleo'}));
    live.emit(request(hari, 'Hari', 2));
    await settled();
    expect(m.requestsWho, t('app.requestsWho', {'names': 'Cleo, Hari'}));
    live.emit(request(lena, 'Lena', 1));
    await settled();
    expect(m.requestsTitle, t('app.requests', {'n': 3}));
    expect(m.requestsWho, t('app.requestsWhoMore', {'names': 'Cleo, Hari', 'n': 1}));
  });

  test('tabs: matches are switched off (no Matches, Live, Upcoming); the counts still work for when they come back', () async {
    final live = await member();
    final m = ChatListViewModel();
    expect(m.tabs, [OcRoomFilter.all, OcRoomFilter.unread]);
    expect(m.homeTabs, [OcHomeTab.chats, OcHomeTab.updates, OcHomeTab.groups, OcHomeTab.calls]);
    live.emit({'type': 'matches', 'matches': [
      {'id': 'aaaaaaaaaaaaaaaaaaaaaaaa', 'sport': 'football', 'home': 'A', 'away': 'B', 'status': 'live', 'minute': 12},
    ]});
    await settled();
    expect(m.tabLabel(OcRoomFilter.live), '${t('chat.filter.live')} 1');
    expect(m.tabLabel(OcRoomFilter.matches), t('chat.filter.matches'));
    live.emit({'type': 'msg', 'm': {'id': 'x', 'by': cleo, 'text': 'hi', 'ts': 1797169000000, 'room': 'aaaaaaaaaaaaaaaaaaaaaaaa', 'reply': null, 'reactions': <String, Object?>{}}});
    await settled();
    expect(m.tabLabel(OcRoomFilter.matches), '${t('chat.filter.matches')} 1');
  });

  test('requests screen: received and sent; answering updates both lists at once', () async {
    final live = await member();
    live.emit(request(cleo, 'Cleo', 3));
    await settled();
    live.emit({'type': 'pm', 'uid': hari, 'rel': {'uid': hari, 'status': 'pending-out', 'at': 5}, 'profiles': {hari: {'name': 'Hari'}}});
    await settled();
    final server = (locator<ApiService>().transport as FakeServer)..on('/chat-api/chat-respond', (_) => {'ok': true});
    final m = RequestsViewModel();
    expect(m.received.single.uid, cleo);
    expect(m.sent.single.uid, hari);
    await m.accept(m.received.single);
    expect(m.received, isEmpty);
    expect(locator<ChatService>().relationOf(cleo), OcRelation.chatting);
    await m.withdraw(m.sent.single);
    expect(m.sent, isEmpty);
    expect(server.calls.last.$2, {'uid': hari, 'action': 'cancel'});
  });
}
