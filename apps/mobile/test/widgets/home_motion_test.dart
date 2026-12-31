// The home (owner, 2026-12-31): "Online now" comes and goes softly, and the header stays while the list moves. Measured
// frame by frame.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_limits.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/common/theme/oc_tokens.dart';
import 'package:talkbie/ui/common/theme/oc_surfaces.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/person/person_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';
import '../tool/render_store_test.dart' show loadFonts;

const ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9c00';
const frame = Duration(milliseconds: 16);

void main() {
  late FakeLive live;
  final shot = GlobalKey();

  Map<String, Object?> on(String uid) => {'c': 'c-$uid', 'by': uid, 'presence': {'room': 'lounge', 'typing': false, 'uid': uid}};
  void delta(List<String> come, List<String> go) => live.emit({'type': 'peersDelta', 'set': [for (final u in come) on(u)], 'del': [for (final u in go) 'c-$u']});
  // (the stream lives outside the test's own clock)
  late WidgetTester t0;
  Future<void> tell(List<String> come, List<String> go) => t0.runAsync(() async {
        delta(come, go);
        await pumpEventQueue();
      });
  Future<void> come(List<String> who) => tell(who, const []);
  Future<void> go(List<String> who) => tell(const [], who);

  Future<void> home(WidgetTester tester, {List<String> online = const [], bool still = false, double height = 844, Widget page = const ChatListView()}) async {
    t0 = tester;
    ChatService.stays = Duration.zero;
    addTearDown(() => ChatService.stays = OcLimits.onlineStays);
    tester.view
      ..physicalSize = Size(390, height)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      if (Platform.environment['OUT'] != null) await loadFonts();
      live = (await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'})).live;
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      live.emit({...fixture('hello_member.json'), 'peers': <Object?>[]});
      live.emit({'type': 'profiles', 'profiles': {cleo: {'name': 'Cleo Test'}}});
      if (online.isNotEmpty) delta(online, const []);
      await settled();
    });
    await tester.pumpWidget(RepaintBoundary(
      key: shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: OcTheme.build(OcTheme.fallback.palette, OcTheme.fallback.style),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: child!),
        home: page,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> draw(WidgetTester tester, String name) async {
    final out = Platform.environment['OUT'];
    if (out == null) return;
    await tester.runAsync(() async {
      final img = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      File('$out/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  final tabs = find.byType(OcFilterTabs<Object>);
  // the first chat: what is under the row
  double y(WidgetTester t) => t.getTopLeft(find.byType(OcChatRow).first).dy;

  /// where the first chat is, in each frame until all is still
  Future<List<double>> frames(WidgetTester tester, {String? as}) async {
    final all = [y(tester)];
    await tester.pump();
    for (var i = 0; i < 60; i++) {
      await tester.pump(frame);
      all.add(y(tester));
      if (as != null && i % 5 == 0) await draw(tester, '$as-${i.toString().padLeft(2, '0')}');
      if (!tester.hasRunningAnimations) break;
    }
    return all;
  }

  void smooth(List<double> all, {required bool down}) {
    final way = (all.last - all.first).abs(), steps = [for (var i = 1; i < all.length; i++) all[i] - all[i - 1]];
    expect(way, greaterThan(90), reason: 'the whole row');
    expect(steps.every((s) => down ? s >= -.01 : s <= .01), isTrue, reason: 'one way, no shaking: $steps');
    expect(steps.map((s) => s.abs()).reduce((a, b) => a > b ? a : b), lessThan(way * .16), reason: 'no jump: $steps');
    expect(steps.where((s) => s.abs() > .01).length, greaterThan(12));
  }

  testWidgets('"Online now" opens softly when the first one comes, and closes softly when the last one goes', (tester) async {
    await home(tester);
    expect(find.byType(OcPeopleStrip), findsNothing);
    final closed = y(tester), fixed = tester.getRect(tabs);
    await come([ben]);
    smooth(await frames(tester, as: 'come'), down: true);
    await go([ben]);
    expect(find.byType(OcPeopleStrip), findsOneWidget, reason: 'he is still seen while the row closes');
    smooth(await frames(tester, as: 'go'), down: false);
    expect(find.byType(OcPeopleStrip), findsNothing);
    expect(y(tester), closed);
    expect(tester.getRect(tabs), fixed);
  });

  testWidgets('a second one grows into the row, and leaves it, while the first makes room; the page stands still', (tester) async {
    await home(tester, online: [cleo]);
    final strip = find.byType(OcPeopleStrip);
    double x() => tester.getCenter(find.descendant(of: strip, matching: find.text('Cleo'))).dx;
    final was = x(), page = y(tester);
    expect(was, closeTo(OcSpace.screen + 32, .5), reason: 'the row starts at the left edge');
    for (final (act, there) in [(() => come([ben]), true), (() => go([ben]), false)]) {
      await act();
      await tester.pump();
      var last = x();
      final steps = <double>[];
      for (var i = 0; i < 60 && (i < 2 || tester.hasRunningAnimations); i++) {
        await tester.pump(frame);
        steps.add((x() - last).abs());
        last = x();
        expect(y(tester), page);
      }
      expect(steps.reduce((a, b) => a > b ? a : b), lessThan(14), reason: '$steps');
      expect(find.descendant(of: strip, matching: find.text('Ben')), there ? findsOneWidget : findsNothing);
      expect(last, there ? closeTo(was + 76, .1) : closeTo(was, .1));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolled down, the chats I read do not move when it comes or goes above them', (tester) async {
    await home(tester, height: 360);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -150));
    await tester.pumpAndSettle();
    final row = find.byType(OcChatRow).hitTestable().first, name = tester.widget<OcChatRow>(row).title;
    Finder same() => find.byWidgetPredicate((w) => w is OcChatRow && w.title == name);
    final at = tester.getTopLeft(same()).dy;
    for (final act in [() => come([ben]), () => go([ben])]) {
      await act();
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        await tester.pump(frame);
        expect(tester.getTopLeft(same()).dy, closeTo(at, .5), reason: 'frame $i');
      }
    }
  });

  testWidgets('the header stays on every tab, with a fine line once the list is under it', (tester) async {
    await home(tester, online: [ben], height: 400);
    final t = locator<ConfigService>().t;
    for (final (i, tab) in ['chats', 'updates', 'groups', 'calls'].indexed) {
      if (i > 0) {
        await tester.tap(find.descendant(of: find.byType(OcDock), matching: find.bySemanticsLabel(t('app.dock.$tab'))).first);
        await tester.pumpAndSettle();
      }
      // (each tab has its own; the one on screen starts at the left edge)
      final heads = find.byKey(const Key('home-header'));
      final head = heads.at([for (final e in heads.evaluate()) (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dx.round()].indexOf(0));
      final was = tester.getRect(head), filters = i == 0 ? tester.getRect(tabs) : null;
      final list = find.byType(CustomScrollView).hitTestable().first;
      final state = tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first);
      expect(state.position.maxScrollExtent, greaterThan(20), reason: '$tab: nothing to scroll');
      await tester.drag(list, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(state.position.pixels, greaterThan(10), reason: tab);
      expect(tester.getRect(head), was, reason: tab);
      // (All · Unread stay with it: owner, 2026-12-31)
      if (i == 0) {
        expect(tester.getRect(tabs), filters);
        expect(filters!.top, was.bottom);
        await draw(tester, 'scrolled');
      }
    }
  });

  for (final (what, page) in [('a chat', const ConversationView(roomId: 'pm:$ben')), ('the page of a person', const PersonView(uid: ben))]) {
    testWidgets('$what: "Online" under the name comes and goes without a jump', (tester) async {
      await home(tester, page: page);
      final config = locator<ConfigService>();
      final words = find.byWidgetPredicate((w) => w is Text && (w.data == config.t('chat.online') || w.data == config.t('pm.onlineNow')));
      // the name, and what is under the line
      final marks = [find.text('Ben Test').first, if (page is PersonView) find.byType(OcSurface).first];
      expect(words, findsNothing);
      for (final there in [true, false]) {
        final before = [for (final f in marks) tester.getTopLeft(f).dy];
        await tell(there ? [ben] : [], there ? [] : [ben]);
        await tester.pump();
        var last = [for (final f in marks) tester.getTopLeft(f).dy];
        expect(last, before, reason: 'nothing jumps in the first frame');
        for (var i = 0; i < 45; i++) {
          await tester.pump(frame);
          final now = [for (final f in marks) tester.getTopLeft(f).dy];
          for (var k = 0; k < now.length; k++) {
            expect((now[k] - last[k]).abs(), lessThan(4), reason: 'frame $i');
          }
          last = now;
        }
        expect(words, there ? findsOneWidget : findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }

  testWidgets('reduce motion: there and gone at once', (tester) async {
    await home(tester, still: true, online: [cleo]);
    await come([ben]);
    await tester.pump();
    expect(find.descendant(of: find.byType(OcPeopleStrip), matching: find.text('Ben')), findsOneWidget);
    await go([ben]);
    await tester.pump();
    await tester.pump();
    expect(find.descendant(of: find.byType(OcPeopleStrip), matching: find.text('Ben')), findsNothing);
    await go([cleo]);
    await tester.pump();
    expect(find.byType(OcPeopleStrip), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });
}
