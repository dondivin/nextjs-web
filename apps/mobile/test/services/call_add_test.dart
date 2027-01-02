import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/call_engine.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/group_call_service.dart';
import 'package:talkbie/services/oc_ring.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/call_add/call_add_view.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_viewmodel.dart';
import 'package:talkbie/ui/views/group_call/group_call_view.dart';

import '../helpers/oc_test_services.dart';
import '../tool/render_store_test.dart' show loadFonts;
import 'calls_test.dart' show FakeEngine;
import 'group_calls_test.dart' hide call, state, entry, room, main;

/// A one-to-one call to which people are added: it becomes a call of several people without a group.
const wide = '7c1e9be452f3730f6bbe9e77', own = 'g:call-1';
Map<String, Object?> state(List<Map<String, Object?>> people, {List<(String, String)> rings = const [], List<String> invited = const [ana, ben, cleo], String by = ana, String status = 'live', String kind = 'voice'}) => {
      'id': wide, 'room': own, 'kind': kind, 'by': by, 'at': DateTime.now().millisecondsSinceEpoch, 'status': status, 'people': people, 'since': DateTime.now().millisecondsSinceEpoch - 125000,
      'invited': invited, 'ringing': [for (final (u, b) in rings) {'uid': u, 'by': b}],
    };
Map<String, Object?> entry(Map<String, Object?> call, {List<String>? busy}) => {'call': call, 'sid': 's-$ana', 'iceServers': [], 'profiles': <String, Object?>{}, 'busy': ?busy};

typedef Talk = ({Phone x, CallService one, FakeEngine e});

/// I called Ben and we talk.
Future<Talk> talking({bool video = false}) async {
  final x = await phone(attach: false);
  late FakeEngine e;
  locator.unregister<CallService>();
  final one = CallService(engine: () => e = FakeEngine());
  locator.registerSingleton<CallService>(one);
  one.attach();
  x.server
    ..on('/chat-api/ice', (_) => {'iceServers': []})
    ..on('/chat-api/call-start', (_) => {'id': 'k1', 'status': 'ringing', 'iceServers': []})
    ..on('/chat-api/call-end', (_) => {'status': 'ended', 'duration': 0})
    ..on('/chat-api/call-ice', (_) => {})
    ..on('/chat-api/gcall-decline', (_) => {})
    ..on('/chat-api/call-add', (_) => entry(state([person(ana), person(ben, sid: 'seat')], rings: [(cleo, ana)]), busy: []));
  await one.start(ben, video: video);
  x.live.emit({'type': 'callAnswer', 'id': 'k1', 'sdp': 'v=0 their answer'});
  await pumpEventQueue();
  e.onLink!(OcCallLink.connected);
  await pumpEventQueue();
  return (x: x, one: one, e: e);
}

void said(Phone x, Map<String, Object?> c, {bool ring = false}) => tell(x, c, ring: ring);

void main() {
  tearDown(() {
    if (locator.isRegistered<CallService>()) locator<CallService>().reset();
  });

  test('I add Cleo: the call goes on as one of several people, without "call ended"; Ben is heard on the old link until the new one stands', () async {
    final k = await talking(), x = k.x;
    expect(sent(x, 'call-start').single['adds'], isTrue, reason: 'my app can do this: the other phone may add people too');
    k.one.toggleMute();
    await k.one.toggleSpeaker();
    expect(k.one.canAdd, isTrue);
    expect(k.one.inCall, {ben});
    await k.one.addPeople([cleo]);
    await pumpEventQueue();
    expect(sent(x, 'call-add').single, {'id': 'k1', 'uids': [cleo], 'cam': false, 'mic': false});
    expect(k.one.current, isNull);
    expect(sent(x, 'call-end'), isEmpty, reason: 'nobody hung up');
    final g = x.calls.current!, e = x.engines.single;
    expect((g.phase, g.muted, g.speaker, g.sid), (OcGroupPhase.active, true, true, 's-$ana'));
    expect(e.muted, isTrue);
    expect(k.one.busy, isTrue);
    expect(x.nav.log.last, contains('/group-call-view'));
    expect(x.nav.log, contains('popUntil'), reason: 'what was open over the call closes');
    expect(x.calls.titleOf(g.info), 'Ben, Cleo');
    expect(k.one.inCall, {ben, cleo});
    // Ben's phone comes over and offers; until the new link stands the old one sounds
    expect(e.log, isEmpty, reason: 'I wait for the offers');
    expect((k.e.closed, x.calls.stillOn(ben)), (false, true));
    said(x, state([person(ana), person(ben)], rings: [(cleo, ana)]));
    x.live.emit({'type': 'gcallSignal', 'id': wide, 'from': ben, 'sid': 's-$ben', 'toSid': 's-$ana', 'sdp': 'v=0 a', 'sdpType': 'offer'});
    await pumpEventQueue();
    expect(e.log, contains('answer $ben'));
    expect(k.e.closed, isFalse);
    e.onLink!(ben, OcCallLink.connected);
    await pumpEventQueue();
    expect((k.e.closed, x.calls.stillOn(ben)), (true, false));
    // I started the first call: I end this one for all
    expect(x.calls.endsForAll, isTrue);
    await x.calls.leave();
    await pumpEventQueue();
    expect(sent(x, 'gcall-leave').single, {'id': wide, 'sid': 's-$ana'});
  });

  test('Ben adds Cleo: my phone goes along with its camera and offers the links; also when the stream was away', () async {
    for (final away in [false, true]) {
      final k = await talking(video: true), x = k.x;
      x.server
        ..on('/chat-api/gcall-join', (_) => entry(state([person(ben), person(ana, cam: true)], rings: [(cleo, ben)], invited: [ben, ana, cleo], kind: 'video')))
        ..on('/chat-api/call-get', (_) => {'call': {'id': 'k1', 'with': ben, 'out': true, 'kind': 'video', 'status': 'ended', 'at': 1, 'duration': 3}, 'moved': wide, 'iceServers': [], 'profiles': <String, Object?>{}});
      away ? x.live.emit(fixture('hello_member.json')) : x.live.emit({'type': 'callMoved', 'id': 'k1', 'to': wide});
      await pumpEventQueue();
      await pumpEventQueue();
      expect(sent(x, 'gcall-join').single, {'id': wide, 'video': true});
      expect(x.engines.single.log, ['offer $ben']);
      expect(x.engines.single.camera, isTrue);
      expect(x.calls.current!.cam, isTrue);
      expect(k.one.current, isNull);
      x.engines.single.onLink!(ben, OcCallLink.connected);
      await pumpEventQueue();
      expect(k.e.closed, isTrue);
      k.one.reset();
    }
  });

  test('it can\'t be: said on the page, the call goes on as it was; both adding at once: asked again', () async {
    final k = await talking(), x = k.x;
    x.server.on('/chat-api/call-add', (_) => throw const OcError(status: 409, message: 'On another call: Cleo Test.', path: '/chat-api/call-add'));
    await k.one.addPeople([cleo]);
    expect(locator<PageNoteService>().last, 'On another call: Cleo Test.');
    expect((k.one.current!.phase, k.one.canAdd, k.e.closed), (OcCallPhase.active, true, false));
    var n = 0;
    x.server.on('/chat-api/call-add', (_) => n++ == 0 ? throw const OcError(status: 410, message: 'over', path: '/chat-api/call-add') : entry(state([person(ben), person(ana)], rings: [(cleo, ana)], invited: [ben, ana, abel, cleo]), busy: [abel]));
    await k.one.addPeople([cleo, abel]);
    await pumpEventQueue();
    expect(n, 2);
    expect(x.engines.single.log, ['offer $ben'], reason: 'Ben made the call of several people: I came in');
    expect(locator<PageNoteService>().last, t('gcall.err.busy', {'name': 'Abel Test'}));
  });

  test('hung up while it was being asked: out of the new call too; sharing a screen: nobody can be added', () async {
    final k = await talking(), x = k.x;
    await k.one.toggleShare();
    expect(k.one.canAdd, isFalse);
    await k.one.stopShare();
    final going = k.one.addPeople([cleo]);
    await k.one.hangUp();
    await going;
    await pumpEventQueue();
    expect(sent(x, 'gcall-leave').single, {'id': wide, 'sid': 's-$ana'});
    expect(x.calls.current, isNull);
  });

  test('I am added: it rings and says who; declining tells them; taken back, it stops', () async {
    final x = await phone();
    x.server.on('/chat-api/gcall-decline', (_) => {});
    final ring = state([person(ben), person(cleo)], rings: [(ana, cleo)], invited: [ben, cleo, ana], by: ben);
    said(x, ring, ring: true);
    await pumpEventQueue();
    expect(x.calls.current!.phase, OcGroupPhase.ringing);
    expect(x.calls.askedBy(x.calls.current!.info), cleo);
    x.calls.decline();
    await pumpEventQueue();
    expect(sent(x, 'gcall-decline').single, {'id': wide});
    expect(x.calls.current, isNull);
    // it goes on without me: the Calls tab lets me in
    said(x, state([person(ben), person(cleo)], invited: [ben, cleo, ana], by: ben));
    final m = ChatListViewModel();
    expect(m.openCalls.map(m.openCallNames), ['Ben, Cleo']);
    x.server.on('/chat-api/gcall-join', (_) => entry(state([person(ben), person(cleo), person(ana)], invited: [ben, cleo, ana], by: ben)));
    m.joinCall(m.openCalls.single);
    await pumpEventQueue();
    expect(x.engines.single.log, ['offer $ben', 'offer $cleo']);
    expect(m.openCalls, isEmpty);
    expect(x.calls.endsForAll, isFalse);
    await x.calls.leave();
    await wait(1100);

    said(x, ring, ring: true);
    await pumpEventQueue();
    said(x, state([person(ben), person(cleo)], invited: [ben, cleo, ana], by: ben));
    await pumpEventQueue();
    expect(x.calls.current, isNull, reason: 'the server says my phone no longer rings');
  });

  test('in it: more people are rung; who doesn\'t come is said to who asked them', () async {
    final k = await talking(), x = k.x;
    await k.one.addPeople([cleo]);
    await pumpEventQueue();
    x.server.on('/chat-api/gcall-add', (_) => {'call': state([person(ana), person(ben)], rings: [(cleo, ana), (abel, ana)], invited: [ana, ben, cleo, abel]), 'busy': <String>[]});
    await k.one.addPeople([abel]);
    expect(sent(x, 'gcall-add').single, {'id': wide, 'sid': 's-$ana', 'uids': [abel]});
    said(x, state([person(ana), person(ben), person(abel)], rings: [(cleo, ana)], invited: [ana, ben, cleo, abel]));
    await pumpEventQueue();
    expect(locator<PageNoteService>().last, isNot(contains('Abel')));
    said(x, state([person(ana), person(ben), person(abel)], invited: [ana, ben, cleo, abel]));
    await pumpEventQueue();
    expect(locator<PageNoteService>().last, t('gcall.notIn', {'name': 'Cleo Test'}));
  });

  test('declined on the ring while the app is closed: who added me is told; a call in a group: nobody', () async {
    final s = FakeServer()..on('/chat-api/gcall-decline', (_) => {});
    for (final from in [own, room0]) {
      await ocDeclineWhileClosed(CallEventActionCallDecline(CallKitParams(id: 'u', extra: {'callId': wide, 'from': from})), token: () async => 't', transport: s);
    }
    expect(s.calls.map((c) => (c.$1, c.$2['id'])), [('/chat-api/gcall-decline', wide)]);
  });

  test('the history: named by its people; a tap asks whom to call', () async {
    final x = await phone();
    x.server.on('/chat-api/calls', (_) => {
          'calls': [],
          'groups': [
            {'id': wide, 'room': own, 'invited': [ben, ana, cleo], 'kind': 'voice', 'by': ben, 'at': 5, 'duration': 90, 'joined': 3, 'missed': false},
          ],
          'more': false,
          'profiles': <String, Object?>{},
        });
    await locator<CallService>().refresh();
    final row = ChatListViewModel().callRows.single;
    expect(row.who.name, 'Ben, Cleo');
  });

  Future<void> show(WidgetTester tester, Widget page, {Size size = const Size(360, 720), double text = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
      home: page,
    )));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> shot(WidgetTester tester, String name) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    await tester.runAsync(() async {
      final img = await tester.firstRenderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary)).toImage(pixelRatio: 1.5);
      File('$out/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  testWidgets('the pages: choose people, those who ring have a tile, big text fits', (tester) async {
    late Talk k;
    await tester.runAsync(() async {
      await loadFonts();
      k = await talking();
      for (final uid in [cleo, abel]) {
        k.x.live.emit({'type': 'pm', 'uid': uid, 'rel': {'uid': uid, 'status': 'accepted', 'at': 1}});
      }
      await pumpEventQueue();
    });
    await show(tester, const CallAddView());
    expect(find.byKey(const Key('call-add-$ben')), findsNothing, reason: 'in the call already');
    await tester.tap(find.byKey(const Key('call-add-$cleo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, 'choose');
    expect(find.byKey(const Key('call-add-chosen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('call-add-go')));
    await tester.runAsync(() => wait(50));
    await tester.pump();
    expect(k.x.nav.log, contains('back null'));
    expect(sent(k.x, 'call-add').single['uids'], [cleo]);
    for (final (name, text) in [('ringing', 1.0), ('ringing-big', 1.6)]) {
      await show(tester, const GroupCallView(), text: text);
      expect(find.text('Ben, Cleo'), findsOneWidget);
      expect(find.byKey(const Key('gcall-tile-$cleo')), findsOneWidget);
      expect(find.textContaining(t('gcall.calling')), findsOneWidget);
      expect(find.textContaining(t('calls.connecting')), findsNothing, reason: 'Ben is still heard');
      expect(find.byKey(const Key('gcall-add')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await shot(tester, name);
    }
    await tester.runAsync(() async => k.one.reset());
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('I am added: the page says who adds me and who is in it', (tester) async {
    late Phone x;
    await tester.runAsync(() async {
      await loadFonts();
      x = await phone();
      said(x, state([person(ben), person(cleo)], rings: [(ana, cleo)], invited: [ben, cleo, ana], by: ben), ring: true);
      await pumpEventQueue();
    });
    await show(tester, const GroupCallView());
    expect(find.text('Ben, Cleo'), findsOneWidget);
    expect(find.text(t('gcall.invites', {'name': 'Cleo Test'})), findsOneWidget);
    await shot(tester, 'asked');
    await tester.runAsync(() async => x.calls.reset());
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the real pages: Add people over the call; when the other one adds somebody it closes and the new page takes the call\'s place', (tester) async {
    late Talk k;
    await tester.runAsync(() async {
      await loadFonts();
      k = await talking();
      locator.unregister<NavigationService>();
      locator.registerSingleton<NavigationService>(NavigationService());
    });
    tester.view
      ..physicalSize = const Size(360, 720)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first),
      navigatorKey: StackedService.navigatorKey,
      onGenerateRoute: (s) => s.name == '/' ? MaterialPageRoute<void>(settings: s, builder: (_) => const Scaffold(body: Text('home'))) : StackedRouter().onGenerateRoute(s),
    )));
    k.one.showScreen();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shot(tester, 'one-to-one');
    await tester.tap(find.byKey(const Key('call-add')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CallAddView), findsOneWidget);
    await tester.runAsync(() async {
      k.x.server.on('/chat-api/gcall-join', (_) => entry(state([person(ben), person(ana)], rings: [(cleo, ben)], invited: [ben, ana, cleo])));
      k.x.live.emit({'type': 'callMoved', 'id': 'k1', 'to': wide});
      await wait(50);
    });
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CallAddView), findsNothing);
    expect(find.byType(GroupCallView), findsOneWidget);
    expect(StackedService.navigatorKey!.currentState!.canPop(), isTrue);
    // over: back where I was, no page of a call left behind
    await tester.runAsync(() async {
      await k.x.calls.leave();
      await wait(1100);
    });
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('home'), findsOneWidget);
    expect(StackedService.navigatorKey!.currentState!.canPop(), isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

const room0 = 'g:$gid';
