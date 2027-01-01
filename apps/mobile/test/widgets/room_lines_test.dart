// The lines a group writes about itself, and a message that can't be read here (yet): how the chat shows them.
// (to look at them: SHOTS=/some/folder [NIGHT=1] [BIG=1.3])
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart' hide group;
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/e2ee_service.dart';
import 'package:talkbie/services/live_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/oc_bubble.dart';
import 'package:talkbie/ui/views/conversation/conversation_items.dart';

import '../helpers/oc_test_services.dart';
import '../tool/render_store_test.dart' show loadFonts;
import '../viewmodels/groups_test.dart' show ana, ben, channelId, gid, group, member, t;

const cam = '6b1e9be452f3730f6bbe9c00';
const room = 'g:$gid';
final now = DateTime.now().millisecondsSinceEpoch;
Map<String, Object?> line(String k, {String? by = ana, String? uid, String? what, bool? off, int ago = 60, String id = '', String to = room, String text = 'its own words'}) => {
      'id': id.isEmpty ? 'l-$k-$ago' : id, 'by': by, 'text': text, 'ts': now - ago * 60000, 'room': to, 'reply': null, 'reactions': <String, Object?>{},
      'sys': {'k': k, 'uid': ?uid, 'what': ?what, 'off': ?off},
    };
Map<String, Object?> sealed(String id, {String by = ben, int ago = 5}) => {
      'id': id, 'by': by, 'text': '', 'ts': now - ago * 60000, 'room': room, 'reply': null, 'reactions': <String, Object?>{},
      'cipher': {'v': 1, 't': 'skm', 'b': base64Encode(utf8.encode('sealed $id')), 'n': 1},
    };
ApiMessage m(Map<String, Object?> j) => ApiMessage.fromJson(j);
const people = {ana: {'name': 'Ana Test'}, ben: {'name': 'Ben Carter'}, cam: {'name': 'Cleo'}};

/// Ana's phone, in the group with these messages
late FakeServer server;
Future<ChatService> start(List<Map<String, Object?>> messages, {int? since, bool e2ee = false}) async {
  server = await member();
  final groups = [{...group(gid), if (e2ee) 'e2ee': true, 'since': ?since}, {...group(channelId), 'kind': 'channel', 'name': 'Bakery News'}];
  server.on('/chat-api/groups', (_) => {'ok': true, 'groups': groups, 'gMsgs': <String, Object?>{}, 'profiles': people});
  (locator<LiveService>() as FakeLive).emit(fixture('hello_member.json')..['groups'] = groups..['gMsgs'] = {gid: messages}..['profiles'] = people..['peers'] = <Object?>[]..['receipts'] = <Object?>[]);
  final e = locator<E2eeService>(), chat = locator<ChatService>();
  await e.start(uid: ana, staff: false);
  bool settled() => chat.messages(room).every((m) => chat.unopened(m) != OcUnopened.opening);
  for (var i = 0; i < 100 && !settled(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  return chat;
}

void main() {
  test('each line in its words: someone, me, and who did it', () async {
    final chat = await start(const []);
    String say(Map<String, Object?> j) => chat.sysLine(m(j));
    expect([
      say(line('created')), say(line('created', by: ben)), say(line('created', by: ben, to: 'g:$channelId')),
      say(line('joined', by: ben)), say(line('joined')), say(line('link', by: ben)), say(line('left', by: ben)),
      say(line('invited', by: ben, uid: cam)), say(line('invited', uid: ben)), say(line('invited', by: ben, uid: ana)),
      say(line('accepted', by: ben, uid: cam)), say(line('accepted', by: ben, uid: ana)), say(line('accepted', uid: ben)),
      say(line('added', by: ben, uid: cam)), say(line('added', by: ben, uid: ana)), say(line('added', uid: ben)),
      say(line('removed', by: ben, uid: cam)), say(line('removed', uid: ben)),
      say(line('name', by: ben, what: 'Bread')), say(line('name', what: 'Bread')),
      say(line('photo', by: ben)), say(line('photo', by: ben, off: true)), say(line('about')),
      say(line('admin', by: ben, uid: ana)), say(line('admin', by: ben, uid: ana, off: true)),
      say(line('somethingnew', by: ben)),
    ], [
      'You created this group', 'Ben Carter created this group', 'Ben Carter created this channel',
      'Ben Carter joined', 'You joined', 'Ben Carter joined with the invite link', 'Ben Carter left',
      'Ben Carter joined, invited by Cleo', 'You joined, invited by Ben Carter', 'Ben Carter joined, invited by you',
      'Ben Carter accepted Cleo’s request to join', 'Ben Carter accepted your request to join', 'You accepted Ben Carter’s request to join',
      'Ben Carter added Cleo', 'Ben Carter added you', 'You added Ben Carter',
      'Ben Carter removed Cleo', 'You removed Ben Carter',
      'Ben Carter changed the name to “Bread”', 'You changed the name to “Bread”',
      'Ben Carter changed the picture', 'Ben Carter removed the picture', 'You changed the description',
      'You’re now an admin', 'You’re no longer an admin',
      'its own words',
    ]);
  });

  test('a line is nobody’s message: not unread, not picked, kept or found; the list shows it without a name', () async {
    final chat = await start([line('joined', by: ben, ago: 1, text: 'Ben Carter joined')]);
    expect(chat.unread(room), 0);
    final row = chat.row(chat.rooms.firstWhere((r) => r.id == room));
    expect((row.preview, row.unread), ('Ben Carter joined', 0));
    final only = chat.messages(room).single, vm = ConversationViewModel(roomId: room);
    expect((vm.canPick(only), chat.canSave(only), vm.canForward(only)), (false, false, false));
    expect(vm.items.whereType<OcMessageItem>(), isEmpty);
    expect(vm.items.whereType<OcNoteItem>().single.text, 'Ben Carter joined');
    expect(await chat.searchMessages('joined'), isEmpty);
    vm.dispose();
  });

  test('a message still waiting: it can only be deleted, isn’t found, and the list says it without a name', () async {
    final chat = await start([sealed('s1')], e2ee: true);
    final x = chat.messages(room).single, vm = ConversationViewModel(roomId: room);
    expect(chat.unopened(x), OcUnopened.waiting);
    expect(x.text, t('e2ee.waiting'));
    expect([for (final a in vm.actions(x)) a.id], ['hide']);
    expect((chat.canSave(x), vm.canForward(x), vm.canTranslate(x)), (false, false, false));
    vm.pick(x);
    expect((vm.canCopyPicked, vm.canForwardPicked), (false, false));
    final row = chat.row(chat.rooms.firstWhere((r) => r.id == room));
    expect((row.preview, row.previewKind), (t('e2ee.waiting'), OcPreviewKind.hint));
    expect(await chat.searchMessages('waiting'), isEmpty);
    vm.dispose();
  });

  test('an encrypted group shows nothing from before I joined, and stops asking for more of it', () async {
    final since = now - 30 * 60000;
    final chat = await start([line('created', by: ben, ago: 90), sealed('old', ago: 60), line('joined', by: cam, ago: 50), line('invited', uid: ben, ago: 29), sealed('new', ago: 5)], e2ee: true, since: since);
    expect([for (final x in chat.messages(room)) x.id], ['l-created-90', 'l-invited-29', 'new']);
    var asked = 0;
    // (the server still has plenty: the app would have gone through all of it)
    server.on('/chat-api/history', (_) => {'ok': true, 'list': [sealed('older${asked++}', ago: 100 + asked)], 'profiles': <String, Object?>{}, 'more': true});
    expect(await chat.loadOlder(room), isFalse);
    expect((asked, chat.hasOlder(room)), (1, false));
    expect(chat.messages(room), hasLength(3));
  });

  testWidgets('the chat: lines in the middle, a waiting message soft and slanted with a clock', (tester) async {
    final big = double.parse(Platform.environment['BIG'] ?? '1');
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = big;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await loadFonts();
      await start([
        line('created', ago: 90), line('invited', by: ben, uid: ana, ago: 80), line('accepted', uid: cam, ago: 70),
        {...sealed('p1', ago: 65), 'text': 'Who brings the bread tomorrow?'}..remove('cipher'),
        line('name', by: ben, what: 'Saturday bakers', ago: 60), sealed('s1', ago: 6),
        {...sealed('p2', by: ana, ago: 4), 'text': 'I can, around nine'}..remove('cipher'),
        {...sealed('s2', by: ana, ago: 3)}, line('left', by: cam, ago: 2),
      ], e2ee: true);
    });
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: OcTheme.build(ocPalettes[Platform.environment['NIGHT'] == null ? ocDefaultPalette : ocPalettes[ocDefaultPalette]!.nightId!]!, OcStyle.fromId(ocDefaultStyle)),
        home: const ConversationView(roomId: room),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    final out = Platform.environment['SHOTS'];
    if (out != null) {
      await tester.runAsync(() async {
        final img = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: 1.5);
        File('$out/lines${Platform.environment['NIGHT'] == null ? '' : '-night'}${big == 1 ? '' : '-big'}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
    if (big == 1) expect(find.text('Ben Carter joined, invited by you'), findsOneWidget);   // (big text: scrolled past)
    final waiting = find.byWidgetPredicate((w) => w is OcQuietWords && w.icon == Icons.schedule_rounded);
    expect(waiting, findsOneWidget);
    final words = tester.widget<Text>(find.descendant(of: waiting, matching: find.byType(Text)));
    expect((words.data, words.style!.fontStyle), (t('e2ee.waiting'), FontStyle.italic));
    // mine, sealed on this phone and lost with it: it will never open
    expect(find.byWidgetPredicate((w) => w is OcQuietWords && w.icon == Icons.lock_outline_rounded), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
