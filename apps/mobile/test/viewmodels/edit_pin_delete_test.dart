import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/chat_room.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/archived/archived_view.dart';
import 'package:oddsclub/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/delete_account/delete_account_view.dart';
import 'package:oddsclub/ui/views/delete_account/delete_account_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> member({Map<String, Object?>? me}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  final hello = fixture('hello_member.json');
  if (me != null) hello['me'] = {...hello['me'] as Map<String, Object?>, ...me};
  s.live.emit(hello);
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  return s;
}

ApiMessage say(FakeLive live, String id, String by, String text, {int? ts, Map<String, Object?> extra = const {}}) {
  final m = {'id': id, 'by': by, 'text': text, 'ts': ts ?? DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}, ...extra};
  live.emit({'type': 'msg', 'm': m});
  return ApiMessage.fromJson(m);
}

void main() {
  group('edit my message', () {
    test('only mine, text, not forwarded, within an hour', () async {
      final x = await member();
      final chat = locator<ChatService>();
      expect(chat.canChange(say(x.live, 'a1', ana, 'Row F')), isTrue);
      expect(chat.canChange(say(x.live, 'a2', ben, 'Row G')), isFalse);
      expect(chat.canChange(say(x.live, 'a3', ana, 'old', ts: DateTime.now().subtract(const Duration(minutes: 61)).millisecondsSinceEpoch)), isFalse);
      expect(chat.canChange(say(x.live, 'a4', ana, 'copy', extra: {'fwd': true})), isFalse);
    });

    test('Edit in the menu → the composer takes the text → Send saves; "edited" next to the time', () async {
      final x = await member();
      final mine = say(x.live, '6b1e9c1c968bc6553d741501', ana, 'Row F');
      await settled();   // (on the phone and on screen before it is edited)
      x.server.on('/chat-api/edit', (b) => {'edited': DateTime.now().millisecondsSinceEpoch});
      final m = ConversationViewModel(roomId: 'lounge');
      expect(m.actions(mine).map((a) => a.id), contains('edit'));
      await m.act(mine, 'edit');
      expect(m.text.text, 'Row F');
      expect(m.replyTitle, t('app.editing'));
      m.text.text = 'Row F, gate 3';
      await m.send();
      expect(x.server.calls.last.$2, {'id': mine.id, 'text': 'Row F, gate 3', 'opId': x.server.calls.last.$2['opId']});
      final now = locator<ChatService>().messages('lounge').firstWhere((e) => e.id == mine.id);
      expect(now.text, 'Row F, gate 3');
      expect(m.timeLabel(now), startsWith(t('app.edited')));
      expect(m.editing, isNull);
      expect(x.server.paths, isNot(contains('/chat-api/send')));   // (no new message)

      await m.act(now, 'edit');
      m.cancelReply();
      expect(m.text.text, isEmpty);
      m.dispose();
    });
  });

  group('pin and archive (B6)', () {
    test('from the account: pins first, the archive out of the list', () async {
      await member(me: {'pinned': ['pm:$ben'], 'archived': <String>[]});
      final chat = locator<ChatService>();
      expect(chat.rows(OcRoomFilter.all).first.room.id, 'pm:$ben');
    });

    test('the row menu pins and archives; the archive opens from its row', () async {
      final x = await member();
      final chat = locator<ChatService>();
      x.server.on('/chat-api/chat-prefs', (b) => {
            'pinned': b['pin'] == true ? [b['room']] : <String>[],
            'archived': b['archive'] == true ? [b['room']] : <String>[],
          });
      final menus = locator<MenuService>() as FakeMenus;
      final m = ChatListViewModel();
      final lounge = chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == 'lounge');
      menus.next = 'pin';
      await m.rowActions(lounge);
      expect(menus.shown.last.actions.map((a) => a.id), containsAll(['pin', 'archive']));
      expect(chat.isPinned('lounge'), isTrue);
      expect(m.rowLabel(lounge), endsWith(t('app.pinnedLabel')));
      menus.next = 'archive';
      await m.rowActions(chat.rows(OcRoomFilter.all).firstWhere((r) => r.room.id == 'lounge'));
      expect(chat.rows(OcRoomFilter.all).map((r) => r.room.id), isNot(contains('lounge')));
      expect(m.archivedCount, 1);
      m.openArchive();
      expect(x.nav.log.last, contains('archived'));
    });

    test('match rooms are not pinned or archived; guests get neither', () async {
      await member();
      final chat = locator<ChatService>();
      expect(chat.canFile(const OcRoom(id: 'aaaaaaaaaaaaaaaaaaaaaaaa', kind: OcRoomKind.match, title: 'A v B')), isFalse);
      expect(chat.canFile(const OcRoom(id: 'lounge', kind: OcRoomKind.lounge, title: 'Lounge')), isTrue);
    });
  });

  group('delete my account (J5)', () {
    test('a name the server no longer knows: "Deleted account"', () async {
      final x = await member();
      x.server.on('/chat-api/profiles', (_) => {'profiles': <String, Object?>{}});
      final chat = locator<ChatService>();
      expect(chat.nameOf('6b1e9be452f3730f6bbe9bff'), '…');
      // (asked after 80 ms; the first start also makes the encryption keys, so wait for it rather than a fixed time)
      for (var i = 0; i < 100 && chat.nameOf('6b1e9be452f3730f6bbe9bff') == '…'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(chat.nameOf('6b1e9be452f3730f6bbe9bff'), t('app.deletedAccount'));
    });

    test('type DELETE, then gone: signed out, back to the start', () async {
      final x = await member();
      x.server.on('/chat-api/delete-account', (_) => {'ok': true});
      final m = DeleteAccountViewModel();
      expect(m.ready, isFalse);
      await m.delete();
      expect(x.server.paths, isNot(contains('/chat-api/delete-account')));
      m.confirm.text = 'delete';
      expect(m.ready, isTrue);
      await m.delete();
      expect(x.server.calls.last.$2, {'confirm': 'DELETE'});
      expect(locator<SessionService>().signedIn, isFalse);
      expect(x.nav.log.last, contains('welcome'));
    });
  });

  testWidgets('archive, delete account and a message being edited build in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late ConversationViewModel unused;
    await tester.runAsync(() async {
      final x = await member(me: {'pinned': <String>[], 'archived': ['lounge']});
      say(x.live, 'b1', ben, 'See you at the gate');
      unused = ConversationViewModel(roomId: 'lounge');
    });
    unused.dispose();
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final s in [const ArchivedView(), const DeleteAccountView(), const ConversationView(roomId: 'lounge')]) {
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
