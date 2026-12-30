// A voice message as text: asked once for the language, written by the phone, kept with its message, gone with it.
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/voice_text.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/api_service.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/db/oc_database.dart';
import 'package:oddsclub/services/db/oc_repositories.dart';
import 'package:oddsclub/services/permission_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/voice_text_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/voice_lang/voice_lang_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';
const english = {'tag': 'en-US', 'name': 'english', 'ready': true}, french = {'tag': 'fr-FR', 'name': 'French', 'ready': true}, dutch = {'tag': 'nl-NL', 'name': 'Dutch', 'ready': false};
String t(String k) => locator<ConfigService>().t(k);

/// the phone's own recogniser
class Phone {
  List<Object?> langs = [french, english, dutch];
  Future<Object?> Function(Map<Object?, Object?> args) read = (_) async => 'We leave at noon.';
  String download = 'ready';
  final calls = <(String, Map<Object?, Object?>)>[];
  final files = <String>[];
  List<Map<Object?, Object?>> get reads => [for (final c in calls) if (c.$1 == 'read') c.$2];

  void answer() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(VoiceTextService.channel, (c) async {
        final a = (c.arguments as Map?) ?? const {};
        calls.add((c.method, a));
        switch (c.method) {
          case 'languages':
            return langs;
          case 'download':
            return download;
          case 'read':
            files.add(File(a['path'] as String).existsSync() ? a['path'] as String : 'missing');
            return read(a);
        }
        return null;
      });
}

late FakeServer server;
late FakeLive live;
late FakeNavigation nav;

Future<Phone> start({List<Object?>? langs}) async {
  final phone = Phone()..answer();
  if (langs != null) phone.langs = langs;
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  server = s.server;
  live = s.live;
  nav = s.nav;
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  live.emit(fixture('hello_member.json'));
  await settled();
  for (final p in ['receipt', 'presence']) {
    server.on('/chat-api/$p', (_) => {'ok': true});
  }
  locator<ApiService>().download = (_, {watch}) async => Uint8List.fromList([0, 0, 0, 24, ...'ftypM4A '.codeUnits, 1, 2, 3, 4]);
  final dir = Directory.systemTemp.createTempSync('voice');
  VoiceTextService.tempDir = () async => dir;
  addTearDown(() => dir.deleteSync(recursive: true));
  return phone;
}

Future<void> arrives(String id) async {
  live.emit({'type': 'msg', 'm': {'id': id, 'by': ben, 'text': '', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'pm:${me}_$ben', 'reply': null, 'reactions': <String, Object?>{}, 'up': 1, 'voice': {'url': '/v.m4a', 'dur': 7.0, 'peaks': [10, 50, 90]}}});
  await settled();
}

ApiMessage held(String id) => locator<ChatService>().messages(pm).firstWhere((m) => m.id == id);
Future<List<OcVoiceTextRow>> rows() async => locator<OcDatabase>().select(locator<OcDatabase>().voiceTexts).get();

Future<ConversationViewModel> chat() async {
  await locator<VoiceTextService>().ready();
  return ConversationViewModel(roomId: pm);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the language is asked once; the text is kept in the database, hidden and shown again; nothing is sent', () async {
    final phone = await start();
    await arrives('v1');
    await arrives('v2');
    final m = await chat();
    expect(locator<VoiceTextService>().langs.map((l) => l.name), ['English', 'French', 'Dutch'], reason: 'the app’s language, the ones already here, the rest');
    expect(m.voiceAction(held('v1'))!.label, t('voiceText.show'));

    nav.results[Routes.voiceLangView] = OcVoiceLang.parse(french);
    server.calls.clear();
    await m.writeVoice(held('v1'));
    expect(nav.last, 'push ${Routes.voiceLangView}');
    await locator<VoiceTextService>().setLang(OcVoiceLang.parse(french)!);   // (the page does)
    expect(m.voiceWords(held('v1')), 'We leave at noon.');
    expect(phone.reads.single, containsPair('lang', 'fr-FR'));
    expect(phone.files.single, endsWith('.m4a'), reason: 'a file the phone knows by its ending');
    // (deleted in the background: a busy computer needs a moment)
    for (var i = 0; i < 200 && File(phone.files.single).existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(File(phone.files.single).existsSync(), isFalse, reason: 'the copy is deleted after');
    expect([for (final r in await rows()) (r.id, r.lang, r.words, r.open)], [('v1', 'fr-FR', 'We leave at noon.', true)]);
    expect(server.calls, isEmpty, reason: 'neither the recording nor the text goes to the server');

    // hidden: kept
    m.voiceAction(held('v1'))!.tap!();
    await settled();
    expect((m.voiceWords(held('v1')), (await rows()).single.open), (null, false));
    m.voiceAction(held('v1'))!.tap!();
    await settled();
    expect(m.voiceWords(held('v1')), 'We leave at noon.');
    expect(phone.reads, hasLength(1), reason: 'not written twice');

    // the next one: no question
    nav.log.clear();
    await m.writeVoice(held('v2'));
    expect(nav.log, isEmpty);
    expect(m.voiceWords(held('v2')), 'We leave at noon.');

    // the app starts again: it is still there
    locator<VoiceTextService>().reset();
    expect(m.voiceWords(held('v1')), isNull);
    await locator<VoiceTextService>().ready();
    expect(m.voiceWords(held('v1')), 'We leave at noon.');
  });

  test('the first time, without a choice nothing is written', () async {
    final phone = await start();
    await arrives('v1');
    final m = await chat();
    await m.writeVoice(held('v1'));
    expect(nav.last, 'push ${Routes.voiceLangView}');
    expect(phone.reads, isEmpty);
    expect(m.voiceAction(held('v1'))!.label, t('voiceText.show'));
  });

  test('a phone that can’t do it offers nothing; one language only: no question; no permission: nothing is read', () async {
    await start(langs: []);
    await arrives('v1');
    expect((await chat()).voiceAction(held('v1')), isNull);

    final phone = await start(langs: [english]);
    await arrives('v1');
    var m = await chat();
    await m.writeVoice(held('v1'));
    expect(m.voiceWords(held('v1')), 'We leave at noon.');

    phone.calls.clear();
    await arrives('v2');
    (locator<PermissionService>() as FakePermissions).states[OcPermission.speech] = OcPermissionState.blocked;
    m = await chat();
    await m.writeVoice(held('v2'));
    expect(phone.reads, isEmpty);
  });

  test('what goes wrong is said under the message, with what to do', () async {
    final phone = await start(langs: [english, french]);
    await locator<VoiceTextService>().setLang(OcVoiceLang.parse(english)!);
    await arrives('v1');
    final m = await chat();
    for (final (code, says, then) in [
      ('none', 'voiceText.none', 'voiceText.other'),
      ('off', 'voiceText.off', 'voiceText.again'),
      ('failed', 'voiceText.failed', 'voiceText.again'),
    ]) {
      phone.read = (_) async => throw PlatformException(code: code);
      await m.writeVoice(held('v1'));
      expect(m.voiceProblem(held('v1')), t(says), reason: code);
      expect(m.voiceAction(held('v1'))!.label, t(then), reason: code);
      expect(await rows(), isEmpty);
    }
    phone.read = (_) async => '  ';
    await m.writeVoice(held('v1'));
    expect(m.voiceProblem(held('v1')), t('voiceText.none'), reason: 'an empty answer is no text');
    phone.read = (_) async => 'At last';
    await m.writeVoice(held('v1'));
    expect((m.voiceProblem(held('v1')), m.voiceWords(held('v1'))), (null, 'At last'));
  });

  test('a language the phone downloads first: read once it is here, or said to come later', () async {
    final phone = await start();
    await arrives('v1');
    final m = await chat(), nl = OcVoiceLang.parse(dutch)!;
    await locator<VoiceTextService>().setLang(nl);
    phone.download = 'later';
    await m.writeVoice(held('v1'));
    expect(m.voiceProblem(held('v1')), t('voiceText.later'));
    expect(phone.reads, isEmpty);
    phone.download = 'ready';
    await m.writeVoice(held('v1'));
    expect(m.voiceWords(held('v1')), 'We leave at noon.');
    expect(locator<VoiceTextService>().lang!.ready, isTrue, reason: 'not downloaded again');
  });

  test('the text goes with its message, also when it is deleted while the phone writes', () async {
    final phone = await start(langs: [english]);
    await arrives('v1');
    await arrives('v2');
    final m = await chat();
    await m.writeVoice(held('v1'));
    final slow = Completer<Object?>();
    phone.read = (_) => slow.future;
    final v2 = held('v2'), writing = m.writeVoice(v2);
    await pumpEventQueue();
    expect(m.voiceAction(v2)!.label, t('voiceText.reading'));
    expect(m.voiceAction(v2)!.tap, isNull);
    await MessageRepository().remove(['v1', 'v2']);
    slow.complete('Too late');
    await writing;
    expect(await rows(), isEmpty);
    expect((m.voiceWords(v2), locator<VoiceTextService>().of('v1')), (null, null));
  });

  test('clearing the chat, and signing out, take the texts too', () async {
    await start(langs: [english]);
    await arrives('v1');
    final m = await chat();
    await m.writeVoice(held('v1'));
    expect(await rows(), hasLength(1));
    await RoomMarkRepository().clear('pm:${me}_$ben', DateTime.now().millisecondsSinceEpoch);
    expect(await rows(), isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await arrives('v3');
    await m.writeVoice(held('v3'));
    expect(await rows(), hasLength(1));
    await locator<OcDatabase>().wipe();
    expect(await rows(), isEmpty);
  });

  test('a database of the version before gets the table and keeps its messages', () async {
    final db = OcDatabase(NativeDatabase.memory(setup: (raw) {
      raw.execute('''
        PRAGMA user_version = 3;
        CREATE TABLE messages (id TEXT NOT NULL PRIMARY KEY, room TEXT NOT NULL, ts INTEGER NOT NULL, up INTEGER NOT NULL DEFAULT 0, json TEXT NOT NULL);
        INSERT INTO messages (id, room, ts, up, json) VALUES ('m1', 'lounge', 100, 0, '{"id":"m1","by":"ben","text":"kept","ts":100,"room":"lounge","reactions":{}}');
      ''');
    }));
    addTearDown(db.close);
    final repo = VoiceTextRepository(db);
    expect(await repo.put('m1', const OcVoiceText(lang: 'en-US', text: 'hello')), isTrue);
    expect(await repo.put('nobody', const OcVoiceText(lang: 'en-US', text: 'x')), isFalse);
    expect((await repo.all())['m1']!.text, 'hello');
    expect((await db.select(db.messages).get()).single.id, 'm1');
  });

  testWidgets('in the chat: Show text writes it under the voice message, a long press copies it', (tester) async {
    await tester.runAsync(() async {
      await start(langs: [english]);
      await arrives('v1');
      await locator<VoiceTextService>().ready();
    });
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final theme = OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first);
    await tester.pumpWidget(MaterialApp(theme: theme, home: const ConversationView(roomId: pm)));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('voice-text-v1')));
    for (var i = 0; i < 30 && find.text('We leave at noon.').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('We leave at noon.'), findsOneWidget);
    expect(find.text(t('voiceText.hide')), findsOneWidget);
    expect(tester.takeException(), isNull);
    final m = ConversationViewModel(roomId: pm);
    expect(m.actions(held('v1')).map((a) => a.id), contains('copy'));
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    await m.act(held('v1'), 'copy');
    expect(copied, 'We leave at noon.');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the language page: ready ones and those to download, a tap gives it back', (tester) async {
    await tester.runAsync(() async {
      await start();
      await locator<VoiceTextService>().ready();
    });
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const VoiceLangView()));
    await tester.pumpAndSettle();
    expect(find.text(t('voiceText.once')), findsOneWidget, reason: 'only Dutch');
    expect(find.text(t('voiceText.private')), findsOneWidget);
    await tester.tap(find.byKey(const Key('voice-lang-fr-FR')));
    await tester.pumpAndSettle();
    expect((nav.args.last as OcVoiceLang).tag, 'fr-FR');
    expect(locator<VoiceTextService>().lang!.tag, 'fr-FR');
    expect(find.byType(OcMark), findsNWidgets(3));
  });
}
