// Disappearing messages and view-once photos on the screens (the encryption side is in services/e2ee_test.dart).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/services/e2ee_service.dart';
import 'package:talkbie/services/expiry_service.dart';
import 'package:talkbie/services/phone_lock.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_items.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/group_info/group_info_viewmodel.dart';
import 'package:talkbie/ui/views/once_viewer/once_viewer_view.dart';
import 'package:talkbie/ui/views/person/person_viewmodel.dart';
import 'package:talkbie/ui/views/timer/timer_view.dart';

import '../helpers/oc_test_services.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const club = '6b1e9be452f3730f6bbe9d01', clubRoom = 'g:$club';
const pm = 'pm:$ben', stored = 'pm:${ana}_$ben';
const day = 86400, week = 604800;
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

typedef Phone = ({FakeServer server, FakeNavigation nav, FakeLive live});

Future<Phone> member({bool admin = false, String kind = 'group', int? groupTimer}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  s.server
    ..on('/chat-api/receipt', (_) => {'ok': true})
    ..on('/chat-api/presence', (_) => {'ok': true})
    ..on('/chat-api/chat-timer', (b) => {'timer': b['seconds']});
  locator<ChatService>().attach();
  s.live.emit({
    ...fixture('hello_member.json'),
    'groups': [
      {
        'id': club, 'name': 'Club', 'description': '', 'rules': '', 'kind': kind, 'join': 'invite', 'members': 3, 'status': 'member', 'canRead': true, 'canPost': true,
        'isAdmin': admin, 'isOwner': false, 'owned': true, 'vis': 'hidden', 'preview': false, 'forward': true, 'questions': <Object?>[], 'answered': true,
        'media': {'view': 'all', 'save': true}, 'timer': ?groupTimer,
      },
    ],
  });
  await settled();
  return s;
}

int _n = 0;
Future<ApiMessage> say(Phone s, String text, {String by = ben, String room = stored, int? ts, Map<String, Object?> extra = const {}}) async {
  final at = ts ?? DateTime.now().millisecondsSinceEpoch + _n;
  final m = {'id': '6b1e9c1c968bc6553d75${(++_n).toRadixString(16).padLeft(4, '0')}', 'by': by, 'text': text, 'ts': at, 'room': room, 'reply': null, 'reactions': <String, Object?>{}, 'up': at, ...extra};
  s.live.emit({'type': 'msg', 'm': m});
  await settled();
  return ApiMessage.fromJson(m);
}

Widget page(Widget home) => MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: home);

void phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  tearDown(() => ocNow = () => DateTime.now().millisecondsSinceEpoch);

  group('disappearing messages', () {
    test('the time of a chat: set by either person, by a group\'s admins only, never in a channel', () async {
      final s = await member();
      final chat = locator<ChatService>();
      expect((chat.hasTimer(pm), chat.canSetTimer(pm), chat.timerOf(pm)), (true, true, 0));
      await chat.setTimer(pm, week);
      expect(s.server.calls.last.$2, containsPair('room', pm));
      expect(chat.timerOf(pm), week);
      expect(PersonViewModel(uid: ben).timer, t('timer.week'));
      expect((chat.hasTimer(clubRoom), chat.canSetTimer(clubRoom)), (true, false));
      expect(chat.hasTimer(OcRoomIds.lounge), isFalse);
      await member(admin: true, groupTimer: day);
      expect(locator<ChatService>().canSetTimer(clubRoom), isTrue);
      expect(GroupInfoViewModel(groupId: club).timer, t('timer.day'));
      await member(admin: true, kind: 'channel');
      expect(locator<ChatService>().hasTimer(clubRoom), isFalse);
    });

    test('offline: nothing changes (no message is written believing it will go)', () async {
      final s = await member();
      final chat = locator<ChatService>();
      s.server.on('/chat-api/chat-timer', (_) => throw const OcError(status: 0));
      await expectLater(chat.setTimer(pm, day), throwsA(isA<OcError>()));
      expect(chat.timerOf(pm), 0);
      expect((await locator<SyncService>().outbox.all()), isEmpty);
    });

    test('the line in the chat says who did what; it is not an unread message and has no menu', () async {
      final s = await member();
      final chat = locator<ChatService>();
      await chat.markSeen(pm);
      final before = chat.unread(pm);
      final m = await say(s, 'Disappearing messages: 7 days', extra: {'note': {'k': 'timer', 's': week}});
      expect(chat.unread(pm), before);
      final line = t('timer.on', {'name': chat.nameOf(ben), 'when': t('timer.week')});
      final room = ConversationViewModel(roomId: pm);
      expect(room.items.whereType<OcNoteItem>().map((n) => n.text), contains(line));
      expect(room.items.whereType<OcMessageItem>().map((x) => x.m.id), isNot(contains(m.id)));
      expect(room.canPick(m), isFalse);
      expect(chat.row(chat.rooms.firstWhere((r) => r.id == pm)).preview, line);
      await say(s, 'x', by: ana, extra: {'note': {'k': 'timer', 's': 0}});
      expect(chat.row(chat.rooms.firstWhere((r) => r.id == pm)).preview, t('timer.youStopped'));
      room.dispose();
    });

    test('a message goes by itself at its time, offline, with its pin and opened copy; the others stay', () async {
      final s = await member();
      final chat = locator<ChatService>();
      final dir = Directory.systemTemp.createTempSync('oc-open');
      ExpiryService.openDir = () async => dir;
      final at = DateTime.now().millisecondsSinceEpoch;
      final goes = await say(s, 'gate code 4411', ts: at, extra: {'exp': at + 700, 'pin': at});
      final stays = await say(s, 'see you there', ts: at + 1);
      File('${dir.path}/${goes.id}-plan.pdf').writeAsStringSync('x');
      File('${dir.path}/${stays.id}-plan.pdf').writeAsStringSync('x');
      // (each under its real name now, which the app that opens it shows; above: how they were kept before)
      final mine = await ExpiryService.keepCopy(goes.id, 'Lake walk: the plan.pdf', [1]), other = await ExpiryService.keepCopy(stays.id, 'plan.pdf', [1]);
      expect(mine.path, '${dir.path}/${goes.id}/Lake walk_ the plan.pdf');
      expect([ExpiryService.safeName('../../x.pdf'), ExpiryService.safeName('...'), ExpiryService.safeName('${'é' * 300}.docx').length], ['_.._x.pdf', 'file', 65]);
      s.server.on('/chat-api/pins', (_) => {'list': [goes.toJson()], 'profiles': <String, Object?>{}});
      await chat.loadPinned(pm);
      expect(chat.pinnedMessages(pm), hasLength(1));
      expect(chat.messages(pm).map((m) => m.id), contains(goes.id));
      expect(chat.canSave(goes), isFalse);

      final version = chat.version;
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      await settled();
      expect(chat.version, greaterThan(version), reason: 'the screen hears of it by itself');
      expect(chat.messages(pm).map((m) => m.id), allOf(contains(stays.id), isNot(contains(goes.id))));
      expect(chat.pinnedMessages(pm), isEmpty);
      expect(await chat.searchMessages('4411'), isEmpty);
      expect(await locator<SyncService>().messages.search('4411'), isEmpty);
      expect(await KeptAnswerRepository().read('pins:$pm'), isNot(contains('4411')));
      expect([for (final f in dir.listSync()) f.path], unorderedEquals(['${dir.path}/${stays.id}-plan.pdf', other.parent.path]));
    });

    testWidgets('the page: a tap picks for everyone; members of a group only see it', (tester) async {
      phoneSize(tester);
      late Phone s;
      await tester.runAsync(() async => s = await member(groupTimer: day));
      await tester.pumpWidget(page(const TimerView(room: pm)));
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('timer-$week')));
        await settled();
      });
      await tester.pump();
      expect(s.server.calls.lastWhere((c) => c.$1 == '/chat-api/chat-timer').$2, allOf(containsPair('room', pm), containsPair('seconds', week)));
      expect(locator<ChatService>().timerOf(pm), week);
      await tester.pumpWidget(page(const TimerView(key: Key('group'), room: clubRoom)));
      await tester.pump();
      expect(find.byKey(const Key('timer-admins')), findsOneWidget);
      expect(find.text(t('timer.day')), findsOneWidget);
      expect(find.text(t('timer.week')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async => locator<ExpiryService>().dispose());
    });
  });

  group('view once', () {
    test('what the bubble says, and what can be done with it', () async {
      final s = await member();
      final room = ConversationViewModel(roomId: pm);
      final mine = await say(s, '', by: ana, extra: {'once': {'by': <String>[]}});
      expect((room.onceText(mine), room.onceDone(mine)), (t('once.toggle'), false));
      final seen = await say(s, '', by: ana, extra: {'once': {'by': [ben], 'over': true}});
      expect((room.onceText(seen), room.onceDone(seen)), (t('once.opened'), true));
      final late = await say(s, '', extra: {'once': {'by': <String>[], 'over': true}});
      expect((room.onceText(late), room.onceReady(late)), (t('once.expired'), false));
      expect(room.quoteLook(late).icon, Icons.photo_outlined);
      final ids = room.actions(late).map((a) => a.id);
      expect(ids, containsAll(['reply', 'hide']));
      for (final no in ['forward', 'copy', 'save', 'pin', 'edit']) {
        expect(ids, isNot(contains(no)));
      }
      expect(room.actions(mine).map((a) => a.id), contains('delete'));
      room.dispose();
      final many = ConversationViewModel(roomId: clubRoom);
      expect(many.onceText(await say(s, '', by: ana, room: clubRoom, extra: {'once': {'by': [ben, 'x']}})), t('once.openedBy', {'n': 2}));
      many.dispose();
    });

    testWidgets('the page: no screenshots, the photo once; it closes when the app is left', (tester) async {
      phoneSize(tester);
      late ApiMessage m;
      await tester.runAsync(() async {
        final s = await member();
        m = await say(s, '', extra: {'once': {'by': <String>[]}});
        locator.unregister<E2eeService>();
        locator.registerSingleton<E2eeService>(_Once());
      });
      final once = locator<E2eeService>() as _Once, phone = locator<PhoneLockService>() as FakePhoneLock;
      await tester.pumpWidget(page(const Scaffold(body: Text('chat'))));
      tester.state<NavigatorState>(find.byType(Navigator)).push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => OnceViewerView(message: m, title: 'Ben', subtitle: '20:14')));
      await tester.pump();
      await tester.pump();
      expect(phone.secured, isTrue);
      // the connection failed: said in words, and tried again
      expect(find.text('no network'), findsOneWidget);
      once.fails = false;
      await tester.tap(find.byKey(const Key('once-retry')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('once-photo')), findsOneWidget);
      expect(find.text('for you only'), findsOneWidget);
      // something else comes over the app: covered; left: closed
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byKey(const Key('once-photo')), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(OnceViewerView), findsNothing);
      expect(find.text('chat'), findsOneWidget);
      expect(phone.secured, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async => locator<ExpiryService>().dispose());
    });
  });
}

/// opens a photo without the server
class _Once extends E2eeService {
  bool fails = true;

  @override
  Future<OcOncePhoto> openOnce(ApiMessage m) async {
    if (fails) throw const OcError(status: 0, message: 'no network');
    return (bytes: Uint8List.fromList(File('assets/brand/talkbie_mark.png').readAsBytesSync()), caption: 'for you only');
  }
}
