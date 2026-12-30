// Motion that felt wrong, measured frame by frame (owner, 29 December 2026: "the transition or animation you are giving
// sometimes are a bit abnormal"). One thing moves at a time, nothing jumps, nothing shakes.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/theme_service.dart';
import 'package:oddsclub/ui/common/theme/oc_chat_look.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2';
const frame = Duration(milliseconds: 16);
Widget app(Widget w, {GlobalKey<NavigatorState>? nav}) => MaterialApp(theme: locator<ThemeService>().theme, navigatorKey: nav, home: w);

int _seq = 0;
Map<String, Object?> said(String text, int ago) => {
      'type': 'msg',
      'm': {'id': '6b1e9c1c968bc6553d74${(4096 + _seq++).toRadixString(16)}', 'by': ben, 'text': text, 'ts': DateTime.now().millisecondsSinceEpoch - ago, 'room': 'pm:${me}_$ben', 'reactions': <String, Object?>{}},
    };

void main() {
  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  setUp(() async {
    await setUpServices();
  });

  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('a page that slides in has everything on it, still ($os)', (t) async {
      phone(t);
      debugDefaultTargetPlatformOverride = os;
      try {
        final nav = GlobalKey<NavigatorState>();
        await t.pumpWidget(app(const Text('home'), nav: nav));
        nav.currentState!.push(MaterialPageRoute<void>(
          builder: (_) => OcPage(actions: [OcButton(label: 'Go', onTap: () {})], children: const [OcScreenTitle(title: 'Title', intro: 'Intro'), OcInset(Text('part')), OcArrive(index: 3, child: Text('late'))]),
        ));
        await t.pump();
        final what = ['Title', 'Intro', 'part', 'late', 'Go'];
        List<double> places() => [for (final x in what) t.getTopLeft(find.text(x, findRichText: true)).dy];
        await t.pump(const Duration(milliseconds: 60));
        final first = places();
        // (its own opacity; the page's, on Android, is the page's)
        for (final x in what) {
          for (final e in find.ancestor(of: find.text(x, findRichText: true), matching: find.byType(Opacity)).evaluate()) {
            expect((e.widget as Opacity).opacity, 1, reason: x);
          }
        }
        await t.pumpAndSettle();
        expect(first, places());
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('a wide button gets a few points smaller when pressed, an icon the usual share', (t) async {
    phone(t);
    await t.pumpWidget(app(Scaffold(body: Column(children: [
      OcPressable(onTap: () {}, child: const SizedBox(key: Key('wide'), width: 390, height: 50)),
      OcPressable(onTap: () {}, child: const SizedBox(key: Key('icon'), width: 48, height: 48)),
    ]))));
    Future<double> pressed(String k) async {
      final g = await t.startGesture(t.getCenter(find.byKey(Key(k))));
      await t.pump(const Duration(milliseconds: 150));
      await t.pump(const Duration(milliseconds: 300));
      final w = t.getRect(find.byKey(Key(k))).width;
      await g.up();
      await t.pumpAndSettle();
      return w;
    }

    expect(await pressed('wide'), closeTo(382, .1));
    expect(await pressed('icon'), closeTo(48 * .93, .1));
  });

  testWidgets('the look of the chats follows a slider at once; another theme changes its colours on the way', (t) async {
    final th = locator<ThemeService>();
    late BuildContext at;
    await t.pumpWidget(ListenableBuilder(listenable: th, builder: (_, _) => app(Builder(builder: (c) {
      at = c;
      return Text('${c.ocLook.textScale} ${c.oc.ground}');
    }))));
    for (final v in [1.1, 1.2, 1.3]) {
      await th.setLook(OcChatLook(textScale: v));
      await t.pump();
      await t.pump(frame);
      expect(at.ocLook.textScale, v);
    }
    await t.pumpAndSettle();
    final day = at.oc.ground;
    await th.toggleNight();
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final between = at.oc.ground;
    await t.pumpAndSettle();
    expect([between == day, between == at.oc.ground], [false, false]);
  });

  testWidgets('to a tab further away: the ones in between are not seen, each keeps its state, and it can be done again', (t) async {
    phone(t);
    var tab = 0;
    late StateSetter set;
    final fields = [for (var i = 0; i < 4; i++) TextEditingController(text: 'page$i')];
    await t.pumpWidget(app(Scaffold(body: StatefulBuilder(builder: (c, s) {
      set = s;
      return OcSwipePages(index: tab, onChanged: (_) {}, children: [for (final f in fields) Center(child: EditableText(controller: f, focusNode: FocusNode(), style: const TextStyle(), cursorColor: Colors.red, backgroundCursorColor: Colors.red))]);
    }))));
    bool seen(int i) => find.text('page$i').evaluate().isNotEmpty && t.getRect(find.text('page$i')).overlaps(const Rect.fromLTWH(1, 0, 388, 844));
    State<StatefulWidget> stateOf(int i) => t.state(find.byWidgetPredicate((w) => w is EditableText && w.controller == fields[i], skipOffstage: false));
    final states = {0: stateOf(0)};
    for (final (to, between) in [(3, [1, 2]), (0, [1, 2]), (2, [1])]) {
      set(() => tab = to);
      await t.pump();
      for (var i = 0; i < 26; i++) {
        expect([for (final b in between) if (seen(b)) b], isEmpty, reason: 'to $to, frame $i');
        await t.pump(frame);
      }
      await t.pumpAndSettle();
      expect([for (var i = 0; i < 4; i++) if (seen(i)) i], [to]);
      states.putIfAbsent(to, () => stateOf(to));
    }
    expect([for (final e in states.entries) identical(stateOf(e.key), e.value)], everyElement(isTrue));
  });

  Future<FakeLive> openChat(WidgetTester t, {int many = 30}) async {
    phone(t);
    late FakeLive live;
    await t.runAsync(() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      live = s.live;
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      live.emit(fixture('hello_member.json'));
      for (var i = 0; i < many; i++) {
        live.emit(said('message $i', (many - i) * 60000 + 20000));
      }
      await settled();
      for (final p in ['receipt', 'presence', 'typing']) {
        s.server.on('/chat-api/$p', (_) => {'ok': true});
      }
    });
    await t.pumpWidget(app(const ConversationView(roomId: 'pm:$ben')));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    return live;
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('the message box stands still while the tray and the keyboard take each other\'s place', (t) async {
    await openChat(t);
    double y() => t.getBottomLeft(find.byType(OcComposer)).dy;
    Future<void> keyboard(double from, double to, {required String what, required double still}) async {
      for (var i = 0; i <= 25; i++) {
        t.view.viewInsets = FakeViewPadding(bottom: from + (to - from) * Curves.easeOut.transform((i / 15).clamp(0, 1)));
        await t.pump(frame);
        expect(y(), closeTo(still, 1), reason: '$what, frame $i');
      }
    }

    void smile() => t.widget<OcComposer>(find.byType(OcComposer)).onStickers!();
    await t.showKeyboard(find.byType(TextField).first);
    t.view.viewInsets = const FakeViewPadding(bottom: 336);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final at = y();
    smile();
    await keyboard(336, 0, what: 'tray', still: at);
    expect(find.byKey(const Key('chat-stickers')), findsOneWidget);
    smile();
    await keyboard(0, 336, what: 'keyboard', still: at);
    await t.pump(const Duration(seconds: 1));
    expect(y(), closeTo(at, 1));
    expect(find.byKey(const Key('chat-stickers')), findsNothing);
    // and with no keyboard at all (a real one is plugged in) the tray goes away by itself
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pump(const Duration(seconds: 1));
    smile();
    await t.pump(const Duration(seconds: 1));
    smile();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(y(), 844);
    await close(t);
  });

  testWidgets('a new message: the chat moves up smoothly, never by a whole message', (t) async {
    final live = await openChat(t);
    double y() => t.getTopLeft(find.text('message 29', findRichText: true).first).dy;
    var last = y();
    final start = last;
    await t.runAsync(() async {
      live.emit(said('hello there', 0));
      await settled();
    });
    for (var i = 0; i < 24; i++) {
      await t.pump(frame);
      expect(last - y(), inInclusiveRange(-.5, 24), reason: 'frame $i');
      last = y();
    }
    expect(start - last, greaterThan(40));
    await close(t);
  });

  test('no shaking curve, and no page that comes at one even speed', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final code = f.readAsStringSync().split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');
      expect(code, isNot(contains('Curves.elastic')), reason: f.path);
      expect(code, isNot(contains('Curves.bounce')), reason: f.path);
      expect(code, isNot(contains('TransitionsBuilders.slide')), reason: f.path);
    }
  });
}
