// What is behind a page stays where it is when the keyboard comes (owner, 2026-12-31). The backgrounds of the themes
// themselves are measured in theme_test.dart; these are the pages that have something else behind them.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/story_service.dart';
import 'package:talkbie/ui/common/theme/oc_chat_look.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/story_post/story_post_view.dart';
import 'package:talkbie/ui/views/story_viewer/story_viewer_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';
const keys = 336.0, top = 844 - keys;

void main() {
  void phone(WidgetTester t) {
    t.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Widget app(Widget home) => MaterialApp(
        theme: OcTheme.build(OcTheme.fallback.palette, OcTheme.fallback.style),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
        home: home,
      );

  Future<void> keyboard(WidgetTester t, double height) async {
    t.view.viewInsets = FakeViewPadding(bottom: height);
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
  }

  Future<void> member(WidgetTester t) => t.runAsync(() async {
        final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
        await locator<ConfigService>().load();
        await locator<SessionService>().restore();
        locator<ChatService>().attach();
        s.live.emit(fixture('hello_member.json'));
        final now = DateTime.now().millisecondsSinceEpoch;
        s.server
          ..on('/chat-api/stories', (_) => {
                'feed': [
                  {
                    'uid': ben, 'unseen': true, 'last': 3,
                    'items': [
                      {
                        'id': 'b1', 'kind': 'text', 'url': null, 'thumb': null, 'text': 'First', 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)', 'duration': null,
                        'at': now - 60000, 'expiresAt': now + 3600000, 'replies': true, 'seen': false, 'reaction': null, 'views': 0,
                      },
                    ],
                  },
                ],
                'profiles': <String, Object?>{},
              })
          ..on('/chat-api/story-view', (_) => {'ok': true});
        await locator<StoryService>().refresh();
        await pumpEventQueue();
      });

  /// the coloured box behind [inside]
  Finder colour(Finder inside) => find.ancestor(of: inside, matching: find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null)).last;

  testWidgets('home: the tabs at the bottom stay down behind the keyboard of a dialog', (t) async {
    phone(t);
    await member(t);
    await t.pumpWidget(app(const ChatListView()));
    await t.pump(const Duration(seconds: 1));
    final before = t.getRect(find.byType(OcDock));
    await keyboard(t, keys);
    expect(t.getRect(find.byType(OcDock)), before);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a text story: its colour stays, the words and the bar come up', (t) async {
    phone(t);
    await member(t);
    await t.pumpWidget(app(const StoryPostView()));
    await t.pump(const Duration(milliseconds: 400));
    final field = find.byKey(const Key('story-text')), bar = find.byWidgetPredicate((w) => w is KeyedSubtree && w.key == const ValueKey('send'));
    await keyboard(t, keys);
    expect(t.getRect(colour(field)), const Rect.fromLTWH(0, 0, 390, 844));
    expect(t.getBottomLeft(bar).dy, top);
    expect(t.getCenter(field).dy, lessThan(top));
    await keyboard(t, 0);
    expect(t.getRect(colour(field)), const Rect.fromLTWH(0, 0, 390, 844));
    expect(t.getBottomLeft(bar).dy, 844);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a story I answer: it stays, the box comes up over it', (t) async {
    phone(t);
    await member(t);
    await t.pumpWidget(app(const StoryViewerView(people: [ben])));
    await t.pump();
    await t.pump();
    final words = find.text('First'), at = t.getRect(words);
    await t.showKeyboard(find.byKey(const Key('story-reply')));
    await keyboard(t, keys);
    expect(t.getRect(words), at);
    expect(t.getBottomLeft(find.byKey(const Key('story-reply'))).dy, inInclusiveRange(top - 60, top));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a wallpaper is as tall with the keyboard up from the start as without it', (t) async {
    phone(t);
    await setUpServices();
    t.view.viewInsets = const FakeViewPadding(bottom: keys);
    await t.pumpWidget(app(const Scaffold(body: OcWallpaperView(wall: OcWall.colour(0xff335577), steady: true, child: SizedBox.expand()))));
    final paint = find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0xff335577));
    expect(t.getSize(paint).height, 844);
    await keyboard(t, 0);
    expect(t.getSize(paint).height, 844);
  });

  test('a new page has the background that stays, or keeps its size', () {
    // (nothing is typed on these)
    const noField = {'once_viewer_view.dart', 'call_view.dart', 'group_call_view.dart', 'startup_view.dart'};
    final wrong = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        if (f.readAsStringSync() case final s when RegExp(r'\bScaffold\(').hasMatch(s) && !s.contains('OcBackground(') && !s.contains('resizeToAvoidBottomInset: false'))
          if (!noField.contains(f.path.split('/').last)) f.path,
    ];
    expect(wrong, isEmpty);
  });
}
