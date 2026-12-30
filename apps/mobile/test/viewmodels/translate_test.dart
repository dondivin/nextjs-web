// J9 Messages in another language: who translates which chat, kept with the message, gone with it, never sent where it shouldn't.
import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/translation.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/db/oc_database.dart';
import 'package:oddsclub/services/db/oc_repositories.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/storage_service.dart';
import 'package:oddsclub/services/translate_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/translate_lang/translate_lang_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';
import 'package:oddsclub/utils/local_lang.dart';
import 'package:stacked_services/stacked_services.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';
String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);

/// the phone's own translator
class Phone {
  List<Object?> langs = [for (final (c, n) in [('en', 'english'), ('fr', 'French'), ('de', 'German')]) {'code': c, 'name': n, 'ready': c != 'de'}];
  Future<Object?> Function(Map<Object?, Object?> a) translate = (a) async => {'text': 'We leave at noon', 'from': 'fr', 'name': 'French'};
  final calls = <(String, Map<Object?, Object?>)>[];
  List<Map<Object?, Object?>> get asked => [for (final c in calls) if (c.$1 == 'translate') c.$2];

  void answer() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(TranslateService.channel, (c) async {
        final a = (c.arguments as Map?) ?? const {};
        calls.add((c.method, a));
        return switch (c.method) { 'languages' => langs, 'translate' => translate(a), _ => null };
      });
}

late FakeServer server;
late FakeLive live;
late FakeNavigation nav;
TranslateService get service => locator<TranslateService>();

Future<Phone> start({bool google = true}) async {
  final phone = Phone()..answer();
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  server = s.server;
  live = s.live;
  nav = s.nav;
  if (!google) server.on('/chat-api/config', (_) => {...fixture('config_en.json'), 'translate': null});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence']) {
    server.on('/chat-api/$p', (_) => {'ok': true});
  }
  server.on('/chat-api/translate', (_) => {'ok': true, 'text': 'Who is going?', 'from': 'rn', 'name': 'Kirundi'});
  await service.ready();
  server.calls.clear();
  return phone;
}

Future<void> arrives(String id, String text, {String? room, Map<String, Object?> more = const {}}) async {
  live.emit({'type': 'msg', 'm': {'id': id, 'by': ben, 'text': text, 'ts': DateTime.now().millisecondsSinceEpoch, 'room': room ?? 'pm:${me}_$ben', 'reply': null, 'reactions': <String, Object?>{}, 'up': 1, ...more}});
  await settled();
}

ApiMessage held(String id, [String room = pm]) => locator<ChatService>().messages(room).firstWhere((m) => m.id == id);
Future<List<OcTranslationRow>> rows() async => locator<OcDatabase>().select(locator<OcDatabase>().messageTranslations).get();
bool askedServer() => server.paths.contains('/chat-api/translate');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a private chat: only the phone translates, although the server could', () async {
    final phone = await start();
    await arrives('a1', 'On part à midi');
    final m = ConversationViewModel(roomId: pm);
    expect(m.actions(held('a1')).map((a) => a.id), contains('translate'));
    await m.act(held('a1'), 'translate');
    expect(m.shownText(held('a1')), 'We leave at noon');
    expect(m.translation(held('a1'))!.text, t('tr.phone', {'lang': 'French'}));
    expect(phone.asked.single, allOf(containsPair('text', 'On part à midi'), containsPair('to', 'en')));
    expect(askedServer(), isFalse);
    // the original and back: kept, not asked again
    m.translation(held('a1'))!.tap!();
    await settled();
    expect((m.shownText(held('a1')), (await rows()).single.open), ('On part à midi', false));
    await m.act(held('a1'), 'translate');
    expect(m.shownText(held('a1')), 'We leave at noon');
    expect(phone.asked, hasLength(1));
    // the app starts again: it is still there
    service.reset();
    expect(m.shownText(held('a1')), 'On part à midi');
    await service.ready();
    expect(m.shownText(held('a1')), 'We leave at noon');
    // edited: what it said before is gone, also from the database
    await arrives('a1', 'On part à une heure', more: {'up': 2, 'edited': 5});
    expect(m.shownText(held('a1')), 'On part à une heure');
    await settled();
    expect(await rows(), isEmpty);
  });

  test('which chats may go to Google: never private, help or encrypted ones, nor a group that isn’t known', () async {
    await start();
    Map<String, Object?> group(String id, String kind, bool? e2ee) => {
          'id': id, 'name': id, 'description': '', 'rules': '', 'kind': kind, 'join': 'request', 'gradient': null, 'photo': null, 'members': 3, 'status': 'member', 'canRead': true, 'canPost': true, 'isAdmin': false,
          'isOwner': false, 'owned': true, 'media': {'view': 'members', 'save': true}, 'vis': 'members', 'preview': false, 'forward': true, 'questions': <Object?>[], 'answered': true, 'e2ee': ?e2ee,
        };
    live.emit(fixture('hello_member.json')..['groups'] = [group('open', 'group', false), group('older', 'group', null), group('sealed', 'group', true), group('channel', 'channel', null)]);
    await settled();
    const want = {pm: false, 'support': false, 'sup:$ben': false, 'g:unknown': false, 'g:sealed': false, 'g:open': true, 'g:older': true, 'g:channel': true, 'lounge': true, '6b1e9be452f3730f6bbe0000': true};
    expect({for (final r in want.keys) r: service.isOpen(r)}, want);
    // …and an encrypted group is offered what the phone can do
    expect([for (final l in service.langs('g:sealed')) l.code], ['en', 'fr', 'de']);
    expect(service.langs('g:open').map((l) => l.code), contains('rn'));
  });

  test('the lounge: the server asks Google, also for Kirundi; when it can’t, the phone tries', () async {
    final phone = await start();
    await arrives('b1', 'Ninde agiye?', room: 'lounge');
    final m = ConversationViewModel(roomId: 'lounge');
    await m.translate(held('b1', 'lounge'));
    expect(m.shownText(held('b1', 'lounge')), 'Who is going?');
    expect(m.translation(held('b1', 'lounge'))!.text, 'Translated from Kirundi by Google Translate');
    expect(phone.asked, isEmpty);

    server.fail('/chat-api/translate', 429, 'No more this month');
    await arrives('b2', 'On part à midi', room: 'lounge');
    await m.translate(held('b2', 'lounge'));
    expect(m.shownText(held('b2', 'lounge')), 'We leave at noon');
    // …and what the phone can't do either is said in the server's words
    phone.translate = (_) async => throw PlatformException(code: 'failed');
    await arrives('b3', 'On part à une heure', room: 'lounge');
    await m.translate(held('b3', 'lounge'));
    expect(m.translation(held('b3', 'lounge')), isA<({String text, String? action, VoidCallback? tap})>().having((x) => x.text, 'text', 'No more this month').having((x) => x.action, 'action', t('tr.again')));
    // already in my language
    server.on('/chat-api/translate', (_) => {'ok': true, 'text': 'Hello', 'from': 'en', 'name': 'English'});
    await arrives('b4', 'Hello there', room: 'lounge');
    await m.translate(held('b4', 'lounge'));
    expect(m.translation(held('b4', 'lounge'))!.text, t('tr.same', {'lang': 'English'}));
    m.translation(held('b4', 'lounge'))!.tap!();
    expect(m.translation(held('b4', 'lounge')), isNull);
  });

  test('Kirundi in a private chat: said honestly, the phone isn’t asked to guess', () async {
    final phone = await start();
    await arrives('c1', 'Murakoze cane bagenzi, tuzobonana ejo');
    final m = ConversationViewModel(roomId: pm);
    await m.translate(held('c1'));
    expect(m.translation(held('c1'))!.text, t('tr.cant', {'lang': 'Kirundi'}));
    expect(phone.asked, isEmpty);
    expect(askedServer(), isFalse);
    expect(await rows(), isEmpty);
  });

  test('a language to download: asked first; no: nothing happens', () async {
    final phone = await start();
    var here = false;
    phone.translate = (a) async => here ? {'text': 'At eight', 'from': 'de', 'name': 'German'} : throw PlatformException(code: 'download', details: {'from': 'de', 'name': 'German', 'mb': 30});
    await arrives('d1', 'Um acht Uhr');
    final said = <String>[];
    Future<void> go(bool yes) => service.translate(held('d1'), pm, const OcTrLang(code: 'en', name: 'English'), download: (l, mb) async {
          said.add('$l $mb');
          here = yes;
          return yes;
        });
    await go(false);
    expect([service.of(held('d1')), service.status('d1'), ...said], [null, null, 'German 30']);
    expect(phone.calls.where((c) => c.$1 == 'download'), isEmpty);
    await go(true);
    expect(service.of(held('d1'))!.text, 'At eight');
    expect(phone.calls.where((c) => c.$1 == 'download').single.$2, {'from': 'de', 'to': 'en'});
  });

  test('what isn’t offered: my own, emoji, a link, a card; without any translator nothing', () async {
    final phone = await start();
    final m = ConversationViewModel(roomId: pm);
    await arrives('e1', '😂😂👏');
    await arrives('e2', 'https://talkbie.com/fr/abc');
    await arrives('e3', 'Salut', more: {'by': me});
    await arrives('e4', 'Salut');
    expect([for (final id in ['e1', 'e2', 'e3', 'e4']) m.canTranslate(held(id))], [false, false, false, true]);
    phone.langs = const [];
    service.phone = const [];
    expect(m.canTranslate(held('e4')), isFalse, reason: 'an older iPhone, a private chat');
    await arrives('e5', 'Salut', room: 'lounge');
    expect(ConversationViewModel(roomId: 'lounge').canTranslate(held('e5', 'lounge')), isTrue);
  });

  test('gone with its message: deleted while it was translated, cleared, signed out', () async {
    final phone = await start();
    await arrives('f1', 'On part à midi');
    final wait = Completer<Object?>(), m = ConversationViewModel(roomId: pm), msg = held('f1');
    phone.translate = (_) => wait.future;
    final going = m.translate(msg);
    await settled();
    expect(m.translation(msg)!.text, t('tr.busy'));
    await arrives('f1', '', more: {'up': 2, 'deleted': true});
    wait.complete({'text': 'We leave at noon', 'from': 'fr', 'name': 'French'});
    await going;
    expect(await rows(), isEmpty);
    phone.translate = (_) async => {'text': 'x', 'from': 'fr', 'name': 'French'};
    await arrives('f2', 'Bonjour à tous');
    await m.translate(held('f2'));
    expect(await rows(), hasLength(1));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await RoomMarkRepository().clear('pm:${me}_$ben', DateTime.now().millisecondsSinceEpoch);
    expect(await rows(), isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await arrives('f3', 'Bonjour');
    await m.translate(held('f3'));
    await locator<OcDatabase>().wipe();
    expect(await rows(), isEmpty);
  });

  test('a database of the version before gets the table and keeps its messages', () async {
    final db = OcDatabase(NativeDatabase.memory(setup: (raw) => raw.execute('''
        PRAGMA user_version = 4;
        CREATE TABLE messages (id TEXT NOT NULL PRIMARY KEY, room TEXT NOT NULL, ts INTEGER NOT NULL, up INTEGER NOT NULL DEFAULT 0, json TEXT NOT NULL);
        INSERT INTO messages (id, room, ts, up, json) VALUES ('m1', 'lounge', 100, 0, '{"id":"m1","by":"ben","text":"kept","ts":100,"room":"lounge","reactions":{}}');
      ''')));
    addTearDown(db.close);
    const tr = OcTranslation(source: 'kept', text: 'gardé', to: 'fr', from: 'English', google: true);
    expect([await TranslationRepository(db).put('m1', tr), await TranslationRepository(db).put('nobody', tr)], [true, false]);
    expect((await TranslationRepository(db).all())['m1']!.text, 'gardé');
  });

  test('Kirundi, Kinyarwanda and Swahili are told from the big languages', () {
    const say = {
      'Ninde agiye ku kabari ka 5 kuraba umukino wa Kigoma?': 'rn|rn/rw',
      'Murakoze cane bagenzi, tuzobonana ejo': 'rn',
      'Amakuru?': 'rn/rw',
      'Mwaramutse, umeze ute?': 'rn/rw',
      'Murakoze cyane, byiza cyane': 'rw',
      'Mimi! Nitafika hapo saa tatu usiku': 'sw',
      'Habari za asubuhi rafiki': 'sw',
      'Asante sana': 'sw',
      'Sawa, tutaonana kesho': 'sw',
    };
    say.forEach((text, want) => expect(want.split('|'), contains(OcLocalLang.of(text)), reason: text));
    for (final other in [
      'See you at the stadium tonight', 'I am in the car, on my way', 'ok', 'haha', 'On part de la gare à midi', 'Je suis à la maison ce soir', 'Tu as vu le match hier ?', 'Il a marqué un but à la fin',
      'Saya mau ke sana besok', 'Ada apa di rumah?', 'La casa es muy bonita', 'Ma non lo so', 'Wir sind da', 'Hij is na de wedstrijd weg', 'Vou para casa', 'Data', 'Papa et mama', 'Na ja',
    ]) {
      expect(OcLocalLang.of(other), isNull, reason: other);
    }
  });

  testWidgets('in the chat: the translation takes the place of the text, with who did it; Show original; Copy takes what shows', (tester) async {
    await tester.runAsync(() async {
      await start();
      await arrives('g1', 'Ninde agiye ku kabari?', room: 'lounge');
    });
    tester.view.physicalSize = const Size(960, 1704);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const ConversationView(roomId: 'lounge')));
    await tester.pump(const Duration(seconds: 1));
    final m = ConversationViewModel(roomId: 'lounge');
    await tester.runAsync(() => m.act(held('g1', 'lounge'), 'translate'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Who is going?'), findsOneWidget);
    expect(find.text('Ninde agiye ku kabari?'), findsNothing);
    expect(find.text('Translated from Kirundi by Google Translate'), findsOneWidget);
    expect(tester.takeException(), isNull);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    await m.act(held('g1', 'lounge'), 'copy');
    expect(copied, 'Who is going?');
    await tester.tap(find.text(t('tr.original')));
    for (var i = 0; i < 20 && find.text('Ninde agiye ku kabari?').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ninde agiye ku kabari?'), findsOneWidget);
    expect(find.text(t('tr.show')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('a chat translated by itself: each message once, as it is read; nothing is said about one that can’t be', () async {
    final phone = await start();
    phone.translate = (a) async => switch (a['text']) {
          'Already English' => throw PlatformException(code: 'same', details: 'English'),
          'Hmm brr' => throw PlatformException(code: 'unknown'),
          _ => {'text': 'EN ${a['text']}', 'from': 'fr', 'name': 'French'},
        };
    final m = ConversationViewModel(roomId: pm);
    Future<void> read() async {
      for (final x in locator<ChatService>().messages(pm)) {
        m.autoTranslate(x);
      }
      await settled();
      await settled();
    }

    await arrives('c1', 'On part à midi');
    await read();
    expect(phone.asked, isEmpty, reason: 'not asked for');
    await service.setAuto(pm, true);
    await arrives('c2', 'Already English');
    await arrives('c3', 'Hmm brr');
    await arrives('c4', 'Bonne nuit');
    await read();
    expect([for (final x in ['c1', 'c2', 'c3', 'c4']) m.shownText(held(x))], ['EN On part à midi', 'Already English', 'Hmm brr', 'EN Bonne nuit']);
    expect([m.translation(held('c2')), m.translation(held('c3'))], [null, null]);
    expect(m.translation(held('c4'))!.text, t('tr.phone', {'lang': 'French'}));
    expect(askedServer(), isFalse, reason: 'a private chat stays on the phone');
    // seen again, and one I want in the original: not asked again
    m.translation(held('c4'))!.tap!();
    await settled();
    final asked = phone.asked.length;
    await read();
    expect((phone.asked.length, m.shownText(held('c4'))), (asked, 'Bonne nuit'));
    // off: the next ones stay as they are
    await service.setAuto(pm, false);
    await arrives('c5', 'À demain');
    await read();
    expect(m.shownText(held('c5')), 'À demain');
    // signed out: forgotten
    await service.setAuto(pm, true);
    service.reset();
    expect(service.auto(pm), isFalse);
    expect(locator<StorageService>().read(OcStorageKeys.translateChats), isNull);
    m.dispose();
  });

  test('by itself in the lounge: a server that says "wait" is left alone for a while, without a word', () async {
    final phone = await start()..langs = [];
    service.reset();
    server.fail('/chat-api/translate', 429, 'Too many');
    await service.setAuto('lounge', true);
    await arrives('d1', 'Ninde agiye?', room: 'lounge');
    await arrives('d2', 'Ejo ni ryari?', room: 'lounge');
    final m = ConversationViewModel(roomId: 'lounge');
    service.phone = const [];
    for (var i = 0; i < 5; i++) {
      m.autoTranslate(held('d1', 'lounge'));
      m.autoTranslate(held('d2', 'lounge'));
      await settled();
    }
    expect(server.paths.where((p) => p == '/chat-api/translate'), hasLength(1));
    expect(m.translation(held('d1', 'lounge')), isNull);
    expect(phone.asked, isEmpty);
    // the chat is opened again later: it goes
    service.tidy();
    server.on('/chat-api/translate', (_) => {'ok': true, 'text': 'Who is going?', 'from': 'rn', 'name': 'Kirundi'});
    m.autoTranslate(held('d1', 'lounge'));
    await settled();
    await settled();
    expect(m.shownText(held('d1', 'lounge')), 'Who is going?');
    m.dispose();
  });

  testWidgets('switched on where the language is chosen; the chat then translates what is on the screen', (tester) async {
    late Phone phone;
    await tester.runAsync(() async {
      phone = await start();
      await arrives('e1', 'On part à midi');
    });
    Widget page(Widget w) => MaterialApp(key: ValueKey(w.runtimeType), theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: w);
    await tester.pumpWidget(page(const TranslateLangView(room: pm)));
    await tester.pump(const Duration(seconds: 1));
    expect(service.auto(pm), isFalse);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('tr-auto')));
      await settled();
    });
    expect(service.auto(pm), isTrue);
    await tester.pumpWidget(page(const ConversationView(roomId: pm)));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(settled);
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('We leave at noon'), findsWidgets);
    expect(find.text('On part à midi'), findsNothing);
    final texts = [for (final a in phone.asked) a['text']];
    expect(texts.toSet().length, texts.length, reason: 'each one once');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the language page says who translates this chat; the pick is kept', (tester) async {
    await tester.runAsync(start);
    Future<void> open(String room) async {
      await tester.pumpWidget(MaterialApp(key: ValueKey(room), theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: TranslateLangView(room: room)));
      await tester.pump(const Duration(seconds: 1));
    }

    await open(pm);
    expect(find.text(t('tr.private')), findsOneWidget);
    expect(find.text('Kirundi'), findsNothing);
    await open('lounge');
    expect(find.text(t('tr.open')), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('tr-lang-rn')));
      await settled();
    });
    expect(service.into('lounge')!.name, 'Kirundi');
    expect(service.into(pm)!.code, 'en', reason: 'the phone can’t do Kirundi: the app’s language');
    expect(find.byType(OcLangPage), findsOneWidget);
    expect(locator<NavigationService>(), nav);
    expect(Routes.translateLangView, isNotEmpty);
  });

  testWidgets('the language page without Google: an open room isn’t said to go there', (tester) async {
    await tester.runAsync(() => start(google: false));
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const TranslateLangView(room: 'lounge')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(t('tr.alone')), findsOneWidget);
    expect(find.text(t('tr.open')), findsNothing);
    expect(find.text('French'), findsOneWidget);
  });
}
