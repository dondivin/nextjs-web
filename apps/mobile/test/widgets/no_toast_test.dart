// Owner's rule (30 Dec 2026): no toasts in the app, nowhere. What worked is seen on the screen itself, or the button says it;
// what did not is a line of the page.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';
import 'package:stacked_services/stacked_services.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';

List<File> _files(String dir, List<String> kinds) =>
    [for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) if (kinds.any(f.path.endsWith) && !f.path.contains('/build/')) f];

void main() {
  group('the code', () {
    test('nothing that floats over a screen', () {
      final bad = RegExp(r'ToastService|OcToast|OverlayEntry|OverlayPortal|SnackBar|SnackbarService|ScaffoldMessenger|showToast|Toast\.makeText');
      final found = [
        for (final f in [..._files('lib', ['.dart']), ..._files('android/app/src', ['.kt', '.java']), ..._files('ios/Runner', ['.swift'])])
          if (bad.hasMatch(f.readAsStringSync())) f.path,
      ];
      expect(found, isEmpty);
    });

    test('"it worked" is never said as a line', () {
      const done = [
        'auth.welcome', 'auth.signedOut', 'auth.codeSent', 'auth.profileSaved', 'profile.photoSaved', 'pm.policy.saved', 'rooms.created', 'rooms.saved', 'rooms.deleted', 'rooms.archived', //
        'rooms.linkCopied', 'rooms.joinedByLink', 'rooms.invitedToast', 'rooms.inviteLinkCreated', 'rooms.inviteLinkResetDone', 'rooms.inviteLinkOffDone', 'groups.joined', 'groups.left', //
        'groups.requested', 'stories.posted', 'stories.deleted', 'stories.replySent', 'stories.mutedToast', 'fwd.done', 'fwd.done1', 'share.done', 'app.answersSaved', 'app.accountDeleted', //
        'app.savedToPhone', 'app.security.resetStopped', 'app.twoStep.saved', 'app.twoStep.changed', 'app.twoStep.turnedOff', 'app.devices.approved', 'app.devices.refused',
      ];
      for (final f in _files('lib', ['.dart'])) {
        for (final (i, line) in f.readAsLinesSync().indexed) {
          if (!line.contains('.say(')) continue;
          for (final k in done) {
            // (signed out by the server is not something the person did)
            if (k == 'auth.signedOut' && f.path.endsWith('start_service.dart')) continue;
            expect(line, isNot(contains("'$k'")), reason: '${f.path}:${i + 1}');
          }
        }
      }
    });

    test('every page that says something has a place for it', () {
      final frame = RegExp(r'\b(OcPage|OcLangPage|OcMapPage|OcPageNotes)\(');
      for (final f in _files('lib/ui/views', ['.dart']).where((f) => RegExp(r'PageNoteService>\(\)|extends OcFormModel').hasMatch(f.readAsStringSync()))) {
        final views = _files(f.parent.path, ['.dart']).map((x) => x.readAsStringSync());
        expect(views.any(frame.hasMatch), isTrue, reason: f.path);
      }
      for (final f in _files('lib/ui', ['.dart'])) {
        final s = f.readAsStringSync();
        if (s.contains('OcPageNotes(') && !s.contains('class OcPageNotes') && !s.contains('OcPageNotes(say:')) expect(s, contains('OcPageNoteSlot('), reason: '${f.path}: the line has nowhere to show');
      }
    });
  });

  Future<void> app(WidgetTester tester, Widget home, {double width = 1170}) async {
    tester.view.physicalSize = Size(width, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(navigatorKey: StackedService.navigatorKey, theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat), home: home));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  final line = find.byType(OcNoteLine);

  testWidgets('a page: over its button, or under its header; it goes by itself, or with a tap; a form keeps it', (tester) async {
    await tester.runAsync(() async {
      await setUpServices();
      await locator<ConfigService>().load();
    });
    final notes = locator<PageNoteService>();
    await app(tester, OcPage(title: 'Page', actions: [OcButton(label: 'Go', onTap: () {})], children: const [Text('part')]), width: 960);
    expect(line, findsNothing);

    notes.say('It did not work because the phone is offline. Try again when you are connected.');
    await settle(tester);
    expect(line, findsOneWidget);
    expect(tester.getBottomLeft(line).dy, lessThanOrEqualTo(tester.getTopLeft(find.byType(OcButton)).dy));
    expect(tester.getTopLeft(line).dy, greaterThan(tester.getBottomLeft(find.text('part')).dy));
    await tester.pump(OcPageNotes.stay);
    await settle(tester);
    expect(line, findsNothing);

    notes.say('A form', stays: true);
    await settle(tester);
    await tester.pump(OcPageNotes.stay * 3);
    await settle(tester);
    expect(line, findsOneWidget, reason: 'until the next try');
    notes.clear();
    await settle(tester);
    expect(line, findsNothing);

    notes.say('Again');
    await settle(tester);
    await tester.tap(line);
    await settle(tester);
    expect(line, findsNothing);

    await app(tester, OcPage(key: UniqueKey(), title: 'No button', children: const [Text('part')]));
    notes.say('Under the header');
    await settle(tester);
    expect(tester.getBottomLeft(line).dy, lessThanOrEqualTo(tester.getTopLeft(find.text('part')).dy), reason: 'the page makes room, nothing is covered');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('something covers the page: said when it is back; a page that closes: said by the one after it', (tester) async {
    await tester.runAsync(() async {
      await setUpServices();
      await locator<ConfigService>().load();
    });
    final notes = locator<PageNoteService>(), nav = StackedService.navigatorKey!;
    await app(tester, const OcPage(title: 'One', children: [Text('one')]));
    showDialog<void>(context: nav.currentContext!, builder: (_) => const Dialog(child: Text('dialog'))).ignore();
    await settle(tester);
    notes.say('While covered');
    await settle(tester);
    expect(line, findsNothing);
    nav.currentState!.pop();
    await settle(tester);
    expect(find.widgetWithText(OcNoteLine, 'While covered'), findsOneWidget);

    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const OcPage(title: 'Two', children: [Text('two')]))).ignore();
    await settle(tester);
    expect(line, findsNothing, reason: 'the line stays with its page');
    notes.say('Two closes', leaving: true);
    await settle(tester);
    expect(line, findsNothing);
    nav.currentState!.pop();
    await settle(tester);
    expect(find.widgetWithText(OcNoteLine, 'Two closes'), findsOneWidget);

    // signed out by the server: every page goes, the start screen says why
    notes.say('Signed out', leaving: true);
    nav.currentState!.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const OcPage(title: 'Start', children: [Text('start')])), (_) => false).ignore();
    await settle(tester);
    expect(find.widgetWithText(OcNoteLine, 'Signed out'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a chat: a line over the message box, gone when I write or by itself', (tester) async {
    await tester.runAsync(() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      s.live.emit(fixture('hello_member.json'));
      await settled();
      for (final p in ['receipt', 'presence']) {
        s.server.on('/chat-api/$p', (_) => {'ok': true});
      }
    });
    final notes = locator<PageNoteService>();
    await app(tester, const ConversationView(roomId: pm));

    notes.say('They are in another call');
    await settle(tester);
    expect(find.widgetWithText(OcNoteLine, 'They are in another call'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'h');
    await settle(tester);
    expect(line, findsNothing);

    notes.say('Too big');
    await settle(tester);
    expect(line, findsOneWidget);
    await tester.pump(ConversationViewModel.noteStays);
    await settle(tester);
    expect(line, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
