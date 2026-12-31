// No toasts: where nothing else on the screen shows that it worked, the button itself says it for a moment (a story answered,
// a photo saved, a link copied); what failed is a line of that page.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/story_service.dart';
import 'package:talkbie/ui/common/oc_gallery.dart';
import 'package:talkbie/ui/common/oc_media_spots.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/invite_link/invite_link_view.dart';
import 'package:talkbie/ui/views/media_viewer/media_viewer_view.dart';
import 'package:talkbie/ui/views/story_viewer/story_viewer_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Map<String, Object?> get _story {
  final now = DateTime.now().millisecondsSinceEpoch;
  return {
    'id': 'b1', 'kind': 'text', 'url': null, 'thumb': null, 'text': 'First', 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', //
    'duration': null, 'at': now - 60000, 'expiresAt': now + 3600000, 'replies': true, 'seen': false, 'reaction': null, 'views': 0,
  };
}

class _Gallery extends OcGallery {
  @override
  final spots = OcMediaSpots();
  @override
  List<OcShot> get shots => const [OcShot(id: 'a', url: 'file:///none.jpg', sharp: true, width: 400, height: 300, title: 'Ana', canSave: true)];
  @override
  Future<String?> bring(OcShot s) async => null;
  @override
  String get closeLabel => 'Close';
  @override
  String get saveLabel => 'Save';
  @override
  String get savedLabel => 'Saved to your photos';
  @override
  String get saveFailedLabel => 'Couldn’t save it.';
}

class _NoRoom extends FakeMedia {
  @override
  Future<void> savePhoto(String url) async => throw StateError('no room');
}

void main() {
  late FakeServer server;
  Future<void> begin(WidgetTester tester, [Future<void> Function()? more]) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      server = s.server;
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      s.live.emit(fixture('hello_member.json'));
      await settled();
      await more?.call();
    });
  }

  Future<void> show(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat), home: home));
    await tester.pump(const Duration(milliseconds: 800));
  }

  Future<void> work(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  String t(String k) => locator<ConfigService>().t(k);

  testWidgets('a story answered: the send button is a tick, then itself again; refused: a line over the answer box', (tester) async {
    await begin(tester, () async {
      server
        ..on('/chat-api/stories', (_) => {
              'feed': [
                {'uid': ben, 'items': [_story], 'unseen': true, 'last': 3},
              ],
              'profiles': <String, Object?>{},
            })
        ..on('/chat-api/story-view', (_) => {'ok': true})
        ..on('/chat-api/story-react', (_) => {'ok': true})
        ..fail('/chat-api/story-reply', 400, 'They no longer take answers.');
      await locator<StoryService>().refresh();
    });
    await show(tester, const StoryViewerView(people: [ben]));
    final send = find.byKey(const Key('story-send'));
    Finder on(IconData i) => find.descendant(of: send, matching: find.byIcon(i));

    await tester.enterText(find.byKey(const Key('story-reply')), 'Nice!');
    await tester.tap(send);
    await work(tester);
    final line = find.widgetWithText(OcNoteLine, 'They no longer take answers.');
    expect(line, findsOneWidget);
    expect(tester.getBottomLeft(line).dy, lessThan(tester.getTopLeft(find.byKey(const Key('story-reply'))).dy));
    expect(find.text('Nice!'), findsOneWidget, reason: 'the words are kept');
    expect(on(Icons.send_rounded), findsOneWidget);

    server.on('/chat-api/story-reply', (_) => {'ok': true, 'id': 'r1', 'message': null});
    await tester.tap(send);
    await work(tester);
    expect(on(Icons.check_rounded), findsOneWidget);
    expect(find.text('Nice!'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(on(Icons.send_rounded), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a photo saved: the button is a tick; not saved: a line at the bottom of the photo', (tester) async {
    await begin(tester);
    await show(tester, MediaViewerView(gallery: _Gallery(), start: 'a'));
    final save = find.byKey(const Key('viewer-save'));
    Finder on(IconData i) => find.descendant(of: save, matching: find.byIcon(i));
    await tester.tap(save);
    await work(tester);
    expect(on(Icons.check_rounded), findsOneWidget);
    expect(find.byTooltip('Saved to your photos'), findsOneWidget);
    expect(find.byType(OcNoteLine), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(on(Icons.download_rounded), findsOneWidget);

    locator.unregister<MediaService>();
    locator.registerSingleton<MediaService>(_NoRoom());
    await tester.tap(save);
    await work(tester);
    expect(find.widgetWithText(OcNoteLine, 'Couldn’t save it.'), findsOneWidget);
    expect(on(Icons.check_rounded), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a link copied: the button says so, then "Copy" again', (tester) async {
    await begin(tester, () async {
      server
        ..on('/chat-api/config', (_) => {...fixture('config_en.json'), 'siteUrl': 'https://talkbie.test'})
        ..on('/chat-api/room-invite', (_) => {'ok': true, 'token': 'tok123'});
      await locator<ConfigService>().load();
    });
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await show(tester, const InviteLinkView(groupId: 'g1'));
    await work(tester);
    await tester.tap(find.text(t('rooms.copy')));
    await work(tester);
    expect(find.text(t('rooms.linkCopied')), findsOneWidget);
    expect(find.byType(OcNoteLine), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(t('rooms.copy')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home: the line is at the top of every tab, in sight; why a call failed is said there, not on the closing call', (tester) async {
    await begin(tester);
    await show(tester, const ChatListView());
    final notes = locator<PageNoteService>();
    notes.say('Offline');
    await work(tester);
    final line = find.widgetWithText(OcNoteLine, 'Offline');
    expect(line, findsOneWidget);
    // (right under the header and its filter tabs, and outside the list: it doesn't scroll away)
    expect(tester.getRect(line).top - tester.getRect(find.byType(OcFilterTabs<Object>)).bottom, inInclusiveRange(0, 24));
    expect(find.ancestor(of: line, matching: find.byType(CustomScrollView)), findsNothing);
    // (a call screen that is about to close is passed over)
    expect(notes.at(CallService.page), isFalse);
    final call = OcNotePlace(id: CallService.page, onScreen: () => true, say: (_, {required problem, required stays}) => fail('said on the page that closes'));
    notes.enter(call);
    expect(notes.at(CallService.page), isTrue);
    notes.say('They can’t be called.', leaving: true);
    notes.leave(call);
    expect(notes.at(CallService.page), isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}
