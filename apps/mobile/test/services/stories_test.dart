import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/services/emoji_service.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/e2ee/oc_sealed.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/models/photo_edit.dart';
import 'package:talkbie/ui/widgets/common/oc_edit_picture.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/story_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/story_post/story_post_view.dart';
import 'package:talkbie/ui/views/story_post/story_post_viewmodel.dart';
import 'package:talkbie/ui/views/story_viewer/story_viewer_view.dart';

import '../helpers/oc_test_services.dart';
import '../helpers/straight_edges.dart';

const ana = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9c00';

Map<String, Object?> item(String id, {bool seen = false, String text = 'Hello', String kind = 'text', int views = 0}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return {
    'id': id, 'kind': kind, 'url': null, 'thumb': null, 'text': text, 'gradient': 'linear-gradient(135deg, #3e63dd, #8e4ec6)',
    'duration': null, 'at': now - 60000, 'expiresAt': now + 3600e3.toInt(), 'replies': true, 'seen': seen, 'reaction': null, 'views': views,
  };
}

Map<String, Object?> feed({bool benSeen = false, bool cleoMuted = false}) => {
      'feed': [
        {'uid': ana, 'items': [item('m1', views: 3)], 'unseen': false, 'last': 1},
        {'uid': cleo, 'items': [item('c1')], 'unseen': true, 'last': 2, 'muted': cleoMuted},
        {'uid': ben, 'items': [item('b1', seen: benSeen), item('b2', seen: benSeen)], 'unseen': !benSeen, 'last': 3},
      ],
      'profiles': {
        cleo: {'name': 'Cleo Test', 'gradient': 'linear-gradient(135deg, #7db342, #2e7d32)', 'avatarUrl': null},
      },
    };

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> signedIn() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await pumpEventQueue();
  return s;
}

void main() {
  test('the feed is kept on the phone: a new start offline shows the stories at once', () async {
    final s = await signedIn();
    s.server.on('/chat-api/stories', (_) => feed());
    final stories = locator<StoryService>();
    await stories.refresh();
    expect(stories.mine.map((i) => i.id), ['m1']);
    expect(stories.others.map((a) => a.uid), [cleo, ben]);

    // a new start, the server out of reach
    s.server.on('/chat-api/stories', (_) => throw const OcError(status: 0, message: 'offline', path: '/chat-api/stories'));
    final again = StoryService()..attach();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await pumpEventQueue();
    expect(again.mine.map((i) => i.id), ['m1']);
    expect(again.of(ben).map((i) => i.id), ['b1', 'b2']);
    expect(again.ringOf(ben), isTrue);
  });

  test('watching shows at once, waits while offline and is sent when the phone is back', () async {
    final s = await signedIn();
    s.server.on('/chat-api/stories', (_) => feed());
    final stories = locator<StoryService>();
    await stories.refresh();
    s.server.on('/chat-api/story-view', (_) => throw const OcError(status: 0, message: 'offline', path: '/chat-api/story-view'));
    stories
      ..watched('b1')
      ..watched('b2');
    expect(stories.unseen(ben), isFalse, reason: 'shown as watched at once');
    expect(stories.startOf(ben), 0);
    await pumpEventQueue();

    // back online: the waiting ones go
    final sent = <String>[];
    s.server.on('/chat-api/story-view', (b) {
      sent.add(b['id']! as String);
      return {'ok': true};
    });
    // (the server now knows: its feed says watched)
    s.server.on('/chat-api/stories', (_) => feed(benSeen: sent.length == 2));
    await stories.refresh();
    expect(sent, containsAll(['b1', 'b2']));
    expect(stories.unseen(ben), isFalse);
  });

  test('the row: new stories first, watched next, muted last; muted people never show "new"', () async {
    final s = await signedIn();
    s.server.on('/chat-api/stories', (_) => feed(cleoMuted: true));
    final stories = locator<StoryService>();
    await stories.refresh();
    expect(stories.others.map((a) => a.uid), [ben, cleo]);
    expect(stories.unseen(cleo), isFalse);
    expect(stories.ringOf(ana), isFalse, reason: 'my own ring is the seen kind');
  });

  test('a text story is posted with who sees it, for how long and answers', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/stories', (_) => feed())
      ..on('/chat-api/story-post', (_) => {'id': 'new1', 'expiresAt': 1});
    final m = StoryPostViewModel(OcStoryStart.text)
      ..typed('Match night!')
      ..setHours(12)
      ..setReplies(false)
      ..nextFont();
    expect(m.canShare, isTrue);
    await m.share();
    final call = s.server.calls.lastWhere((c) => c.$1 == '/chat-api/story-post').$2;
    expect(call['kind'], 'text');
    expect(call['audience'], 'contacts');
    expect(call['hours'], '12');
    expect(call['replies'], 'false');
    // for contacts: end-to-end encrypted, the words and colours only inside the cipher (opened with the kept keys)
    expect(call['sealed'], 'true');
    expect(call.containsKey('text'), isFalse);
    final keys = jsonDecode((await KeptAnswerRepository().read('storyKeys:new1'))!) as Map;
    final cipher = jsonDecode(call['cipher'] as String) as Map;
    final inside = jsonDecode(utf8.decode(OcFileCrypto.decrypt(base64Decode(cipher['b'] as String), keys['c'] as String))) as Map;
    expect(inside['text'], 'Match night!');
    expect(inside['gradient'], startsWith('linear-gradient('));
    expect(inside['font'], 'condensed', reason: 'the font chosen with "Aa" goes with it');
  });

  test('a story for everyone is not encrypted (like a channel)', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/stories', (_) => feed())
      ..on('/chat-api/story-post', (_) => {'id': 'new2', 'expiresAt': 1});
    final m = StoryPostViewModel(OcStoryStart.text)..typed('Open to all');
    m.audience = ApiStoryItemAudience.everyone;
    await m.share();
    final call = s.server.calls.lastWhere((c) => c.$1 == '/chat-api/story-post').$2;
    expect((call['sealed'], call['text']), (null, 'Open to all'));
  });

  test('a photo goes as it is, or painted with what was put on it; a video takes what is on it as its overlay', () async {
    final s = await signedIn();
    s.server
      ..on('/chat-api/stories', (_) => feed())
      ..on('/chat-api/story-post', (_) => {'id': 'new1', 'expiresAt': 1});
    const original = OcUpload(bytes: [1, 2, 3], filename: 'p.jpg', contentType: 'image/jpeg');
    const painted = OcUpload(bytes: [9, 9], filename: 'story.png', contentType: 'image/png');
    var asked = 0;
    Future<OcUpload?> paint() async {
      asked++;
      return painted;
    }

    // (for everyone: not encrypted, so the files are seen as they are)
    // untouched: the photo itself, nothing painted
    final plain = StoryPostViewModel(OcStoryStart.photo)..audience = ApiStoryItemAudience.everyone..photo = const OcPickedPhoto(upload: original, width: 3, height: 4);
    await plain.share(paint: paint);
    expect(asked, 0);
    expect(s.server.uploads.last.$2['file']!.filename, 'p.jpg');

    // a sticker on it: painted in
    final stuck = StoryPostViewModel(OcStoryStart.photo)
      ..audience = ApiStoryItemAudience.everyone
      ..photo = const OcPickedPhoto(upload: original, width: 3, height: 4)
      ..board.add(OcEmojiLayer(emoji: '😀'));
    expect(stuck.edited, isTrue);
    await stuck.share(paint: paint);
    expect(asked, 1);
    expect(s.server.uploads.last.$2['file']!.filename, 'story.png');

    // cropped only (on the crop screen): painted too
    final cropped = StoryPostViewModel(OcStoryStart.photo)
      ..photo = const OcPickedPhoto(upload: original, width: 3, height: 4)
      ..image = await createTestImage(width: 30, height: 40);
    (locator<NavigationService>() as FakeNavigation).results[Routes.photoCropView] = const OcCrop(rect: Rect.fromLTWH(0, .25, 1, .5), turns: 1);
    await cropped.cropPhoto(Rect.zero);
    expect((locator<NavigationService>() as FakeNavigation).last, contains(Routes.photoCropView));
    expect(cropped.board.crop.turns, 1);
    expect(cropped.edited, isTrue);
    await cropped.share(paint: paint);
    expect(asked, 2);

    // the crop screen cancelled: nothing changes
    final kept = StoryPostViewModel(OcStoryStart.photo)
      ..photo = const OcPickedPhoto(upload: original, width: 3, height: 4)
      ..image = await createTestImage(width: 30, height: 40);
    await kept.cropPhoto(Rect.zero);
    expect(kept.board.crop.isNone, isTrue);
    expect(kept.edited, isFalse);

    // a video with a line drawn: the video itself, and the drawing as its overlay
    const clip = OcUpload(bytes: [5], filename: 'v.mp4', contentType: 'video/mp4');
    const thumb = OcUpload(bytes: [6], filename: 't.jpg', contentType: 'image/jpeg');
    final film = StoryPostViewModel(OcStoryStart.video)..audience = ApiStoryItemAudience.everyone..video = const OcPickedVideo(upload: clip, thumb: thumb, width: 9, height: 16, seconds: 8);
    film.board.draw(OcStroke(color: ocEditColors.first.$1, width: .01)..points.add(const Offset(.5, .5)));
    await film.share(paint: paint);
    final files = s.server.uploads.last.$2;
    expect(files['file']!.filename, 'v.mp4');
    expect(files['overlay']!.filename, 'story.png');
  });

  testWidgets('the editor: a sticker and a text go on the photo, a tap on the text changes it', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await signedIn();
    });
    // a 1 × 1 picture
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');
    (locator<MediaService>() as FakeMedia).nextPhoto = OcPickedPhoto(upload: OcUpload(bytes: png, filename: 'p.png', contentType: 'image/png'), width: 300, height: 400);
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const StoryPostView(start: OcStoryStart.photo)),
    ));
    // (until the photo is read)
    for (var i = 0; i < 100 && find.byKey(const Key('editor-stickers')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    // a sticker
    await tester.tap(find.byKey(const Key('editor-stickers')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('emoji-😀')));
    await tester.pump();
    expect(find.text('😀'), findsOneWidget);

    // a text
    await tester.tap(find.byKey(const Key('editor-text')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('editor-layer-text')), 'Kick-off!');
    await tester.tap(find.byKey(const Key('editor-text-box')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('editor-text-done')));
    await tester.pump();
    expect(find.text('Kick-off!'), findsOneWidget);

    // a tap on it: typed again
    await tester.tap(find.text('Kick-off!'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('editor-layer-text')), 'Kick-off at 8!');
    await tester.tap(find.byKey(const Key('editor-text-done')));
    await tester.pump();
    expect(find.text('Kick-off at 8!'), findsOneWidget);
    expect(find.text('Kick-off!'), findsNothing);

    // the settings: a dialog, not a sheet
    await tester.tap(find.byKey(const Key('story-audience')));
    await tester.pump();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byKey(const Key('story-audience-row')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Updates tab shows the stories: mine, then the people; + opens New story as a bottom sheet', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final s = await signedIn();
      s.server.on('/chat-api/stories', (_) => feed());
      await locator<StoryService>().refresh();
    });
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ChatListView()),
    ));
    await tester.pump();
    expect(find.byKey(const Key('story-mine')), findsNothing, reason: 'the stories live in the Updates tab, not in Chats');
    await tester.tap(find.byIcon(Icons.donut_large_rounded));
    await tester.pump();
    expect(find.byKey(const Key('story-mine')), findsOneWidget);
    expect(find.byKey(const Key('story-$ben')), findsOneWidget);
    expect(find.byKey(const Key('story-$cleo')), findsOneWidget);
    await tester.tap(find.byKey(const Key('story-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('oc-sheet-handle')), findsOneWidget, reason: 'a bottom sheet, like WhatsApp');
    for (final id in ['text', 'photo', 'video', 'camera']) {
      expect(find.byKey(Key('oc-sheet-tile-$id')), findsOneWidget, reason: 'what to make: tiles in a grid');
    }
    expect(find.byKey(const Key('oc-sheet-tile-privacy')), findsNothing, reason: 'privacy is a setting: a row under the tiles');
    expect(find.text(locator<ConfigService>().t('stories.photo')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the viewer: text on its colour, a tap on the right goes on, my story shows its views', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final s = await signedIn();
      s.server
        ..on('/chat-api/stories', (_) => {
              'feed': [
                {'uid': ana, 'items': [item('m1', text: 'Mine', views: 3)], 'unseen': false, 'last': 1},
                {'uid': ben, 'items': [item('b1', text: 'First'), item('b2', text: 'Second')], 'unseen': true, 'last': 3},
              ],
              'profiles': <String, Object?>{},
            })
        ..on('/chat-api/story-view', (_) => {'ok': true});
      await locator<StoryService>().refresh();
    });
    Widget app(Widget home) => MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
          child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: home),
        );
    await tester.pumpWidget(app(const StoryViewerView(people: [ben])));
    await tester.pump();
    await tester.pump();
    expect(find.text('First'), findsOneWidget);
    expect(find.byKey(const Key('story-reply')), findsOneWidget);
    // held on its way down: smaller, its edges still straight
    final g = await tester.startGesture(const Offset(200, 300));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 50));
    await tester.pump();
    expect(tester.getTopLeft(find.byType(PageView)).dy, greaterThan(40));
    expectStraight(tester, find.byType(PageView));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('First'), findsOneWidget, reason: 'it waits under the finger');
    await g.up();
    await tester.pump();
    expect(tester.getTopLeft(find.byType(PageView)).dy, 0, reason: 'let go too early: back in its place');
    // up: answer
    await tester.fling(find.byType(PageView), const Offset(0, -200), 1500);
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('story-reply'))).focusNode!.hasFocus, isTrue);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    // any emoji as the reaction; the story waits behind the sheet
    await tester.runAsync(() => locator<EmojiService>().load());
    await tester.tap(find.byKey(const Key('story-react-more')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('First'), findsOneWidget);
    await tester.tap(find.byKey(const Key('emoji-😀')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(locator<StoryService>().of(ben).first.reaction, '😀');
    expect(find.text('😀'), findsOneWidget);
    // down: closed
    final nav = locator<NavigationService>() as FakeNavigation;
    final closed = nav.log.length;
    await tester.fling(find.byType(PageView), const Offset(0, 200), 1500);
    await tester.pump();
    expect(nav.log.skip(closed), [startsWith('back')]);
    await tester.pumpWidget(app(const StoryViewerView(key: Key('again'), people: [ben])));
    await tester.pump();
    await tester.pump();
    await tester.tapAt(const Offset(350, 420));
    await tester.pump();
    await tester.pump();
    expect(find.text('Second'), findsOneWidget);
    expect(locator<StoryService>().unseen(ben), isFalse);

    await tester.pumpWidget(app(const StoryViewerView(key: Key('mine'), people: [ana])));
    await tester.pump();
    await tester.pump();
    expect(find.text('Mine'), findsOneWidget);
    expect(find.byKey(const Key('story-views')), findsOneWidget);
    expect(find.byKey(const Key('story-reply')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
