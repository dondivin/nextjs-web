import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/app_lock_service.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/phone_lock.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/services/storage_service.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/app_lock/app_lock_view.dart';
import 'package:talkbie/ui/views/locked/lock_gate.dart';

import '../helpers/oc_test_services.dart';

String t(String k, [Map<String, Object> v = const {}]) => locator<ConfigService>().t(k, v);
var _now = DateTime(2027, 1, 1, 12);

/// [kept]: the setting in the keychain (minutes), null = off
Future<(AppLockService, FakePhoneLock)> open({String? kept}) async {
  await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test', OcStorageKeys.appLock: ?kept});
  await locator<ConfigService>().load();
  AppLockService.clock = () => _now;
  final lock = locator<AppLockService>();
  await lock.restore();
  addTearDown(() => WidgetsBinding.instance.removeObserver(lock));
  await locator<SessionService>().restore();
  return (lock, locator<PhoneLockService>() as FakePhoneLock);
}

void leave(AppLockService l) {
  for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
    l.didChangeAppLifecycleState(s);
  }
}

Future<void> comeBack(AppLockService l, [Duration away = Duration.zero]) async {
  _now = _now.add(away);
  for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    l.didChangeAppLifecycleState(s);
  }
  await settled();
}

void main() {
  test('off by default; the phone is asked before it goes on, and before it goes off', () async {
    final (lock, phone) = await open();
    expect(lock.on, isFalse);
    leave(lock);
    await comeBack(lock, const Duration(days: 1));
    expect(lock.visible, isFalse);
    phone.next = OcUnlock.no;
    await lock.turnOn();
    expect(lock.on, isFalse);
    phone.next = OcUnlock.yes;
    await lock.turnOn();
    expect(lock.on, isTrue);
    expect(phone.hidden, isTrue);
    expect(lock.visible, isFalse, reason: 'I am here: not locked right away');
    phone.next = OcUnlock.no;
    await lock.turnOff();
    expect(lock.on, isTrue);
    phone.next = OcUnlock.yes;
    await lock.turnOff();
    expect(lock.on, isFalse);
    expect(phone.hidden, isFalse);
    expect(await locator<StorageService>().readSecret(OcStorageKeys.appLock), isNull);
  });

  test('a new start is locked, whatever the time chosen; the time is kept', () async {
    final (lock, _) = await open(kept: '60');
    expect(lock.visible, isTrue);
    expect(lock.after, OcLockAfter.hour);
    await lock.unlock();
    expect(lock.visible, isFalse);
  });

  test('"as soon as I leave" locks on leaving; the other times count', () async {
    final (lock, phone) = await open(kept: '0');
    await lock.unlock();
    phone.next = OcUnlock.no;
    leave(lock);
    expect(lock.visible, isTrue, reason: 'locked before the app is shown again');
    await comeBack(lock);
    expect(lock.visible, isTrue);

    phone.next = OcUnlock.yes;
    await lock.unlock();
    await lock.setAfter(OcLockAfter.quarter);
    phone.next = OcUnlock.no;
    leave(lock);
    await comeBack(lock, const Duration(minutes: 14, seconds: 59));
    expect(lock.visible, isFalse);
    leave(lock);
    await comeBack(lock, const Duration(minutes: 15));
    expect(lock.visible, isTrue);
  });

  test("the phone's clock put back locks too", () async {
    final (lock, phone) = await open(kept: '15');
    await lock.unlock();
    phone.next = OcUnlock.no;
    leave(lock);
    await comeBack(lock, const Duration(hours: -3));
    expect(lock.visible, isTrue);
  });

  test('coming back asks by itself once; cancelled, the button asks again; no endless questions', () async {
    final (lock, phone) = await open(kept: '0');
    await lock.unlock();
    phone
      ..next = OcUnlock.no
      ..asked = 0
      // the phone's passcode page sends the app to the background and back, while it asks
      ..during = () {
        leave(lock);
        unawaited(comeBack(lock));
      };
    leave(lock);
    await comeBack(lock);
    expect(phone.asked, 1);
    expect(lock.visible, isTrue);
    // the passcode was right: Android gives the answer first, then brings the app back
    phone
      ..next = OcUnlock.yes
      ..during = () => leave(lock);
    await lock.unlock();
    await comeBack(lock, const Duration(seconds: 9));
    expect(phone.asked, 2);
    expect(lock.visible, isFalse);
    // left again: asked again
    phone.during = null;
    leave(lock);
    await comeBack(lock);
    expect(phone.asked, 3);
  });

  test('choosing a photo does not lock, unless the picker stays open more than 2 minutes', () async {
    final (lock, phone) = await open(kept: '0');
    await lock.unlock();
    phone.next = OcUnlock.no;
    Future<void> pick(Duration away) async {
      final photo = Completer<void>();
      final done = lock.picking(() => photo.future);
      leave(lock);
      photo.complete();
      await done;
      await comeBack(lock, away);
    }

    await pick(const Duration(seconds: 40));
    expect(lock.visible, isFalse);
    await pick(const Duration(minutes: 3));
    expect(lock.visible, isTrue);
    phone.next = OcUnlock.yes;
    await lock.unlock();
    phone.next = OcUnlock.no;
    leave(lock);
    expect(lock.visible, isTrue, reason: 'the picker is closed: leaving locks again');
  });

  test('a call goes through the lock; the chats under it do not', () async {
    final (lock, _) = await open(kept: '0');
    final calls = locator<CallService>();
    PageRoute<void> page(String name) => MaterialPageRoute(settings: RouteSettings(name: name), builder: (_) => const SizedBox());
    lock.routes.didPush(page(Routes.chatListView), null);
    expect(lock.visible, isTrue);
    calls.current = OcCall(id: 'c1', peer: 'p', video: false, out: false, phase: OcCallPhase.incoming);
    expect(lock.visible, isTrue, reason: 'a call, but its screen is not on top');
    final call = page(Routes.callView);
    lock.routes.didPush(call, null);
    expect(lock.visible, isFalse);
    final chat = page(Routes.conversationView);
    lock.routes.didPush(chat, call);
    expect(lock.visible, isTrue, reason: 'a tapped notification opened a chat over the call');
    lock.routes.didPop(chat, call);
    calls.current!.phase = OcCallPhase.ended;
    expect(lock.visible, isTrue);
  });

  test('the phone lost its own lock: nobody is shut out; signing out forgets the setting', () async {
    var (lock, phone) = await open(kept: '0');
    phone.next = OcUnlock.noPhoneLock;
    await lock.unlock();
    expect(lock.on, isFalse);
    expect(locator<PageNoteService>().last, t('app.lock.gone'));

    (lock, phone) = await open(kept: '0');
    await locator<StartService>().signedOut();
    expect(lock.on, isFalse);
    expect(await locator<StorageService>().readSecret(OcStorageKeys.appLock), isNull);
  });

  testWidgets('the lock page lies over the app: nothing under it can be touched or read, and it stays as it was', (tester) async {
    late AppLockService lock;
    late FakePhoneLock phone;
    await tester.runAsync(() async => (lock, phone) = await open(kept: '0'));
    phone.next = OcUnlock.no;
    var taps = 0;
    final text = TextEditingController(text: 'half a message');
    await tester.pumpWidget(MaterialApp(
      theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first),
      builder: (_, child) => OcLockGate(child: child!),
      home: Scaffold(body: Column(children: [TextField(controller: text), TextButton(onPressed: () => taps++, child: const Text('Secret chat'))])),
    ));
    await tester.pump();
    expect(find.text(t('app.lock.locked', {'name': 'TalkBie'})), findsOneWidget);
    expect(phone.asked, 1, reason: 'asked by itself');
    await tester.tap(find.text('Secret chat'), warnIfMissed: false);
    expect(taps, 0);
    final reader = tester.ensureSemantics();
    expect(find.semantics.byLabel('Secret chat'), findsNothing);
    phone.next = OcUnlock.yes;
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('app-unlock')));
      await settled();
    });
    await tester.pump();
    // the lock page goes softly: while it does, it takes no touch and isn't read out
    expect(find.semantics.byLabel('Secret chat'), findsOne);
    expect(find.byKey(const Key('app-unlock')).hitTestable(), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byKey(const Key('app-unlock')), findsNothing);
    // locked again: covered in the very next frame
    phone.next = OcUnlock.no;
    await tester.runAsync(() async {
      lock.didChangeAppLifecycleState(AppLifecycleState.paused);
      await settled();
    });
    await tester.pump();
    expect(find.byKey(const Key('app-unlock')).hitTestable(), findsOneWidget);
    expect(tester.widgetList<FadeTransition>(find.ancestor(of: find.byKey(const Key('app-unlock')), matching: find.byType(FadeTransition))).last.opacity.value, 1);
    expect(find.semantics.byLabel('Secret chat'), findsNothing);
    phone.next = OcUnlock.yes;
    await tester.runAsync(() async {
      lock.didChangeAppLifecycleState(AppLifecycleState.resumed);   // (it asks by itself)
      await settled();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byKey(const Key('app-unlock')), findsNothing);
    await tester.tap(find.text('Secret chat'));
    expect(taps, 1);
    expect(text.text, 'half a message');
    // iPhone: a plain page for the app switcher, gone when I'm back
    AppLockService.coverWhenInactive = true;
    addTearDown(() => AppLockService.coverWhenInactive = false);
    Future<void> state(AppLifecycleState s) async {
      await tester.runAsync(() async {
        lock.didChangeAppLifecycleState(s);
        await settled();
      });
      await tester.pump();
    }

    await state(AppLifecycleState.inactive);
    expect(find.semantics.byLabel('Secret chat'), findsNothing);
    await state(AppLifecycleState.resumed);
    expect(find.semantics.byLabel('Secret chat'), findsOne);
    reader.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the setting page: on shows the times; no phone lock says what to do', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late AppLockService lock;
    late FakePhoneLock phone;
    await tester.runAsync(() async => (lock, phone) = await open());
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first), home: const AppLockView()));
    Future<void> tap(String text) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(text));
        await settled();
      });
      await tester.pump();
    }

    final use = t('app.lock.use', {'name': 'TalkBie'});
    phone.next = OcUnlock.noPhoneLock;
    await tap(use);
    expect(lock.on, isFalse);
    expect(locator<PageNoteService>().last, t('app.lock.needPhone'));
    expect(find.text(t('app.lock.after15')), findsNothing);
    phone.next = OcUnlock.yes;
    await tap(use);
    await tester.pumpAndSettle();   // (the times open softly)
    await tap(t('app.lock.after15'));
    expect(lock.after, OcLockAfter.quarter);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
