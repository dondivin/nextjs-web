// The emoji tray: every emoji, found by its English or French name, the last ones used, skin tones, and how it writes in
// the message box.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/emoji_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/storage_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/emoji_tray/emoji_tray.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';
import 'package:oddsclub/utils/text_edit.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';
final _theme = OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first);

Future<EmojiService> service() async {
  await setUpServices();
  await locator<ConfigService>().load();
  final e = locator<EmojiService>();
  await e.load();
  return e;
}

Future<void> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence']) {
    s.server.on('/chat-api/$p', (_) => {'ok': true});
  }
  s.server.on('/chat-api/stickers', (_) => {'stickers': <Object?>[]});
}

void main() {
  final measured = EmojiService.width;
  setUp(() => EmojiService.width = (_) => 20);
  tearDown(() => EmojiService.width = measured);
  String t(String k) => locator<ConfigService>().t(k);

  group('the list', () {
    test('all of them, in eight sections with a name; none twice', () async {
      final e = await service();
      expect([for (final g in e.groups) g.id], ['people', 'animals', 'food', 'activities', 'travel', 'objects', 'symbols', 'flags']);
      final all = [for (final g in e.groups) for (final x in g.list) x.char];
      expect([all.length, all.toSet().length], [1849, 1849]);
      for (final must in ['😀', '❤️', '👍', '🙏', '⚽', '🇧🇮', '🇷🇼', '🇫🇷', '🥹', '👨‍👩‍👧']) {
        expect(all, contains(must));
      }
      for (final g in e.groups) {
        expect(t('emoji.${g.id}'), isNot('emoji.${g.id}'));
      }
    });

    test('what this phone can\'t draw is left out', () async {
      EmojiService.width = (c) => c == '🥹' ? 12 : c == '❤️‍🔥' ? 44 : 20;
      final all = [for (final g in (await service()).groups) for (final x in g.list) x.char];
      expect([all.contains('🥹'), all.contains('❤️‍🔥'), all.contains('😀'), all.length], [false, false, true, 1847]);
    });

    test('found by words in English or French, accents or not', () async {
      final e = await service();
      List<String> f(String q) => [for (final x in e.search(q)) x.char];
      expect(f('burundi'), ['🇧🇮']);
      expect(f('red heart').first, '❤️');
      expect(f('cœur').toSet().intersection({'❤️', '💙', '💔'}), hasLength(3));
      expect(f('coeur'), f('cœur'));
      expect(f('étoile'), contains('⭐'));
      expect(f('FOOTBALL'), contains('⚽'));
      expect([f('⚽'), f('  '), f('zzzz')], [['⚽'], <String>[], <String>[]]);
      expect([e.search('burundi').single.name('fr').replaceAll(RegExp(r'\s'), ' '), e.search('⚽').single.name('en')], ['drapeau : Burundi', 'soccer ball']);
    });

    test('the last ones used, newest first, kept on the phone; broken data is nothing', () async {
      final e = await service();
      for (final c in ['😀', '⚽', '😀']) {
        await e.used(c);
      }
      expect([e.recent, EmojiService().recent], [['😀', '⚽'], ['😀', '⚽']]);
      await locator<StorageService>().write(OcStorageKeys.recentEmoji, '{"a":1}');
      await locator<StorageService>().write(OcStorageKeys.emojiTones, 'not json');
      expect(EmojiService().recent, isEmpty);
    });

    test('skin tones: the right characters, and mine is remembered', () async {
      final e = await service();
      OcEmojiItem x(String c) => e.search(c).single;
      expect(EmojiService.variants(x('👍')), ['👍', '👍🏻', '👍🏼', '👍🏽', '👍🏾', '👍🏿']);
      expect(EmojiService.variants(x('✌️'))[1], '✌🏻');
      expect(EmojiService.variants(x('👩‍💻'))[5], '👩🏿‍💻');
      expect([x('👍').toned, x('😀').toned, x('⚽').toned], [true, false, false]);
      await e.tone(x('👍'), '👍🏾');
      expect([e.shown(x('👍')), EmojiService().shown(x('👍')), e.shown(x('👎'))], ['👍🏾', '👍🏾', '👎']);
      await e.tone(x('👍'), '👍');
      expect(EmojiService().shown(x('👍')), '👍');
    });
  });

  test('writing: where the cursor is, over what is selected, at the end; a whole emoji is deleted at once', () {
    final c = TextEditingController();
    OcTextEdit.insert(c, '😀');
    expect([c.text, c.selection.baseOffset], ['😀', 2]);
    c.value = const TextEditingValue(text: 'Hi Ben', selection: TextSelection.collapsed(offset: 2));
    OcTextEdit.insert(c, '👋🏾');
    expect([c.text, c.selection.baseOffset], ['Hi👋🏾 Ben', 6]);
    OcTextEdit.deleteBack(c);
    expect([c.text, c.selection.baseOffset], ['Hi Ben', 2]);
    c.selection = const TextSelection(baseOffset: 3, extentOffset: 6);
    OcTextEdit.insert(c, '⚽');
    expect(c.text, 'Hi ⚽');
    c.selection = const TextSelection(baseOffset: 0, extentOffset: 2);
    OcTextEdit.deleteBack(c);
    expect(c.text, ' ⚽');
    c.value = const TextEditingValue(text: '👨‍👩‍👧');
    OcTextEdit.deleteBack(c);
    OcTextEdit.deleteBack(c);
    expect(c.text, '');
    c.dispose();
  });

  Future<void> chat(WidgetTester tester, {Size size = const Size(390, 844), double text = 1, bool still = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: _theme,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still, textScaler: TextScaler.linear(text)), child: child!),
      home: const ConversationView(roomId: pm),
    ));
    await tester.pump();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('composer-stickers')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    await tester.pump();
  }

  Finder box() => find.descendant(of: find.byType(OcComposer), matching: find.byType(TextField));
  String written(WidgetTester tester) => tester.widget<TextField>(box()).controller!.text;
  Finder tile(String c) => find.byKey(ValueKey('emoji-$c'));

  testWidgets('the smile opens the emoji: taps write in the message, delete takes them back, a section is one tap away', (tester) async {
    await tester.runAsync(member);
    await chat(tester);
    await open(tester);
    expect(find.byType(EmojiTray), findsOneWidget);
    await tester.tap(tile('😀'));
    await tester.tap(tile('😃'));
    await tester.pump();
    expect(written(tester), '😀😃');
    expect(find.byKey(const Key('composer-send')), findsOneWidget);
    await tester.tap(find.byKey(const Key('emoji-delete')));
    await tester.pump();
    expect(written(tester), '😀');
    await tester.tap(find.byKey(const Key('emoji-section-flags')));
    await tester.pump();
    expect(tile('🇧🇮').evaluate().isNotEmpty || tile('🏁').evaluate().isNotEmpty, isTrue);
    expect(tester.widget<OcPressable>(find.byKey(const Key('emoji-section-flags'))).selected, isTrue);
    await tester.drag(find.byKey(const Key('emoji-all')), const Offset(0, 20000));
    await tester.pumpAndSettle();
    expect(tester.widget<OcPressable>(find.byKey(const Key('emoji-section-people'))).selected, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('held: the five tones; the one chosen is written and stays', (tester) async {
    await tester.runAsync(member);
    await chat(tester, size: const Size(390, 1800));
    await open(tester);
    await tester.drag(find.byKey(const Key('emoji-all')), const Offset(0, -1000));
    await tester.pump();
    final e = locator<EmojiService>().groups.first.list.firstWhere((x) => x.toned && tile(x.char).hitTestable().evaluate().isNotEmpty);
    await tester.longPress(tile(e.char));
    await tester.pump();
    final tones = EmojiService.variants(e);
    expect(find.descendant(of: find.byKey(const Key('emoji-tones')), matching: find.byType(OcPressable)), findsNWidgets(6));
    await tester.tap(find.descendant(of: find.byKey(const Key('emoji-tones')), matching: find.text(tones[4])));
    await tester.pump();
    await tester.pump();
    expect(written(tester), tones[4]);
    expect([find.byKey(const Key('emoji-tones')).evaluate().length, locator<EmojiService>().shown(e), locator<EmojiService>().recent], [0, tones[4], [tones[4]]]);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('searching on a small phone with big text and the keyboard: a row to pick from, the message box stays in sight', (tester) async {
    await tester.runAsync(member);
    await chat(tester, size: const Size(320, 568), text: 1.3);
    await open(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('emoji-search-start')));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 253);
    await tester.pump();
    await tester.enterText(find.descendant(of: find.byType(EmojiTray), matching: find.byType(TextField)), 'burundi');
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(box().hitTestable(), findsOneWidget);
    expect(tester.getRect(tile('🇧🇮')).bottom, lessThanOrEqualTo(568 - 253));
    await tester.tap(tile('🇧🇮'));
    await tester.pump();
    expect(written(tester), '🇧🇮');
    await tester.enterText(find.descendant(of: find.byType(EmojiTray), matching: find.byType(TextField)), 'zzzz');
    await tester.pump();
    expect(find.text(t('emoji.none')), findsOneWidget);
    await tester.tap(find.byKey(const Key('emoji-search-close')));
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('emoji-all')), findsOneWidget);
    expect(tester.takeException(), isNull);
    // the keyboard for a message again: the tray leaves
    // (it waits for the keyboard, which comes up over it)
    await tester.tap(box());
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 253);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byType(EmojiTray), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('with motion: opening it while the keyboard leaves never runs out of room', (tester) async {
    await tester.runAsync(member);
    await chat(tester, size: const Size(320, 568), text: 1.3, still: false);
    await tester.tap(box());
    tester.view.viewInsets = const FakeViewPadding(bottom: 253);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('composer-stickers')));
    for (var k = 253.0; k >= 0; k -= 23) {
      tester.view.viewInsets = FakeViewPadding(bottom: k);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'keyboard $k');
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(EmojiTray), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  test('changing a message: emoji yes, stickers and GIFs no', () async {
    await member();
    final m = ConversationViewModel(roomId: pm)..stickerTab = OcStickerTab.team;
    expect([m.canEmoji, m.canSticker, m.trayTab], [true, true, OcStickerTab.team]);
    m.editing = locator<ChatService>().messages(pm).firstOrNull ?? (throw 'no message in the sample');
    expect([m.canEmoji, m.canSticker, m.trayTab], [true, false, OcStickerTab.emoji]);
    m.editing = null;
    m.dispose();
  });
}
