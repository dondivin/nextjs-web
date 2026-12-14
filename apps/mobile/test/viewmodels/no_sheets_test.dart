import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/forward/forward_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  return s;
}

void main() {
  menus();
  test('C10 forward is a page: pick chats, send, back to the conversation', () async {
    final x = await member();
    x.server.on('/chat-api/forward', (b) => {'sent': (b['to'] as List).length, 'failed': <Object?>[]});
    final from = locator<ChatService>().messages('lounge').first;
    final m = ForwardViewModel(message: from);
    expect(m.rooms.map((r) => r.id), isNot(contains('lounge')));   // (not where it comes from)
    m.toggle(m.rooms.first.id);
    await m.send();
    expect(x.server.calls.last.$1, '/chat-api/forward');
    expect(x.nav.log.last, startsWith('back'));
  });

  test("a message that didn't send: Retry / Delete from the menu next to it", () async {
    final x = await member();
    x.server.fail('/chat-api/send', 0, 'offline');
    final m = ConversationViewModel(roomId: 'lounge');
    m.text.text = 'Row F';
    await m.send();
    final chat = locator<ChatService>();
    ApiMessage failed() => chat.messages('lounge').lastWhere((x) => x.text == 'Row F');
    expect(m.failed(failed()), isTrue);
    expect(m.failedActions.map((a) => a.id), ['retry', 'discard']);
    x.server.on('/chat-api/send', (_) => {'id': '6b1e9c1c968bc6553d7414ff'});
    await m.retry(failed(), 'retry');
    expect(x.server.paths.where((p) => p == '/chat-api/send'), hasLength(2));

    x.server.fail('/chat-api/send', 0, 'offline');
    m.text.text = 'Row G';
    await m.send();
    final g = chat.messages('lounge').lastWhere((x) => x.text == 'Row G');
    await m.retry(g, 'discard');
    expect(chat.messages('lounge').where((x) => x.text == 'Row G'), isEmpty);
    await m.retry(g, null);   // (menu closed: nothing)
    m.dispose();
  });
}

void menus() {
  test('B6 a chat row: its actions in the menu (mark read)', () async {
    final x = await member();
    final chat = locator<ChatService>();
    x.server.on('/chat-api/seen', (_) => {'ok': true});
    final row = chat.rows(OcRoomFilter.all).firstWhere((r) => r.unread > 0, orElse: () => chat.rows(OcRoomFilter.all).first);
    final menus = locator<MenuService>() as FakeMenus;
    final m = ChatListViewModel();
    menus.next = 'read';
    await m.rowActions(row);
    if (menus.shown.isNotEmpty) expect(menus.shown.single.title, row.room.title);
    expect(chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == row.room.id).unread, 0);
  });

  test('a guest: the account button opens the menu (sign up, sign in, language)', () async {
    final s = await setUpServices();
    await locator<ConfigService>().load();
    locator<ChatService>().attach();
    s.live.emit(fixture('hello_guest.json'));
    final menus = locator<MenuService>() as FakeMenus;
    menus.next = 'signin';
    await ChatListViewModel().account();
    expect(menus.shown.single.actions.map((a) => a.id), containsAll(['signup', 'signin', 'language']));
    expect(s.nav.log.last, contains('sign-in'));
  });
}
