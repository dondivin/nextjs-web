// A second device, on the screens: the choice at the end of signing in, the waiting page, the page that compares the codes,
// the list in Security, signing out, and calls that ring on both.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';

import 'package:oddsclub/services/call_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/db/oc_repositories.dart';
import 'package:oddsclub/services/device_service.dart';
import 'package:oddsclub/services/devices_service.dart';
import 'package:oddsclub/services/e2ee_service.dart';
import 'package:oddsclub/services/security_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/toast_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/account/account_viewmodel.dart';
import 'package:oddsclub/ui/views/backup/backup_viewmodel.dart';
import 'package:oddsclub/ui/views/link_approve/link_approve_view.dart';
import 'package:oddsclub/ui/views/link_approve/link_approve_viewmodel.dart';
import 'package:oddsclub/ui/views/link_waiting/link_waiting_view.dart';
import 'package:oddsclub/ui/views/link_waiting/link_waiting_viewmodel.dart';
import 'package:oddsclub/ui/views/security/security_view.dart';
import 'package:oddsclub/ui/views/security/security_viewmodel.dart';
import 'package:oddsclub/ui/views/sign_in/sign_in_viewmodel.dart';
import 'package:oddsclub/ui/views/sign_in_code/sign_in_code_viewmodel.dart';
import 'package:oddsclub/ui/views/sign_in_devices/sign_in_devices_view.dart';
import 'package:oddsclub/ui/views/sign_in_devices/sign_in_devices_viewmodel.dart';
import 'package:oddsclub/ui/views/sign_in_password/sign_in_password_viewmodel.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:oddsclub/services/db/oc_database.dart';
import 'package:stacked_services/stacked_services.dart';

import '../helpers/oc_phones.dart';
import '../helpers/oc_test_services.dart';
import '../services/calls_test.dart' show FakeEngine;

String t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);
FakeNavigation nav() => locator<NavigationService>() as FakeNavigation;
Future<void> soon([int ms = 60]) async {
  await Future<void>.delayed(Duration(milliseconds: ms));
  await pumpEventQueue();
}

final _in10 = DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch;
Map<String, Object?> asks({bool both = true}) => {'ok': true, 'next': 'devices', 'device': {'name': 'Pixel 8', 'platform': 'android'}, 'both': both, 'max': 2};

/// a new device, the code of the sign-in typed
Future<FakeServer> atCode({Map<String, Object?>? answer}) async {
  final s = await setUpServices();
  await locator<ConfigService>().load();
  s.server
    ..on('/chat-api/auth-start', (_) => {'ok': true, 'id': 'ch1', 'token': 'sec1', 'via': 'device', 'email': 'a***@oddsclub.test', 'expiresAt': _in10, 'resendIn': 60, 'device': {'name': 'Pixel 8', 'platform': 'android'}})
    ..on('/chat-api/auth-verify', (_) => answer ?? asks());
  final m = SignInViewModel()..field('email').text = 'ana@oddsclub.test';
  await m.sendCode();
  final code = SignInCodeViewModel()..field('code').text = '123456';
  await code.verify();
  code.dispose();
  return s.server;
}

/// my devices as `devices` lists them, on the main phone
Map<String, Object?> list(List<Map<String, Object?>> others) => {
      'current': {'id': 'dev-1', 'name': 'Pixel 8', 'platform': 'android', 'app': '1.0.2', 'signedInAt': 1796000000000, 'lastSeenAt': 1796000000000, 'active': true},
      'others': others,
      'max': 2,
      'history': <Object?>[],
    };
Map<String, Object?> tablet(FakeRelay relay, {bool waiting = true}) =>
    {'id': 'dev-2', 'name': 'Android tablet', 'platform': 'android', 'app': '1.0.2', 'n': 2, 'waiting': waiting, 'signedInAt': 1796000000000, 'lastSeenAt': 1796000000000, 'identityKey': relay.keys['$ana.2']?.identityKey};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('signing in beside my main phone', () {
    test('"Keep both": the server is told, then the waiting page', () async {
      final s = await atCode();
      expect(s.calls.firstWhere((c) => c.$1 == '/chat-api/auth-start').$2['device'], containsPair('link', true));
      expect(nav().last, 'push ${Routes.signInDevicesView}');
      final m = SignInDevicesViewModel();
      expect((m.main, m.bothOk, m.max), ('Pixel 8', true, 2));
      s.on('/chat-api/auth-devices', (_) => {'next': 'done', ...session('Ana Test'), 'linked': true});
      await m.choose(true);
      expect(s.calls.last.$1 == '/chat-api/auth-devices' || s.paths.contains('/chat-api/auth-devices'), isTrue);
      expect(s.calls.lastWhere((c) => c.$1 == '/chat-api/auth-devices').$2, {'id': 'ch1', 'token': 'sec1', 'both': true});
      expect(locator<SessionService>().signedIn, isTrue);
      expect(nav().last, 'clear ${Routes.linkWaitingView}');
      expect(locator<DevicesService>().linking, OcLinking.waiting);
    });

    test('"Only this device": signed in as before, the chats open', () async {
      final s = await atCode();
      s.on('/chat-api/auth-devices', (_) => {'next': 'done', ...session('Ana Test')});
      await SignInDevicesViewModel().choose(false);
      expect(s.calls.lastWhere((c) => c.$1 == '/chat-api/auth-devices').$2['both'], false);
      expect(nav().last, 'clear ${Routes.chatListView}');
      expect(locator<DevicesService>().linking, OcLinking.no);
    });

    test('after the two-step password too; a server error leaves the choice open', () async {
      final s = await atCode(answer: {'ok': true, 'next': 'password', 'hint': 'my dog'});
      s.on('/chat-api/auth-password', (_) => asks(both: false));
      final p = SignInPasswordViewModel()..field('password').text = 'rex2026';
      await p.submitPassword();
      expect(nav().last, 'push ${Routes.signInDevicesView}');
      final m = SignInDevicesViewModel();
      expect(m.bothOk, isFalse, reason: 'too many devices already');
      s.fail('/chat-api/auth-devices', 0, 'offline');
      await m.choose(false);
      expect(m.choosing, isNull);
      expect(locator<SessionService>().signedIn, isFalse);
      s.on('/chat-api/auth-devices', (_) => {'next': 'done', ...session('Ana Test')});
      await m.choose(false);
      expect(nav().last, 'clear ${Routes.chatListView}');
    });

    test('a tablet says so in its name', () async {
      DeviceService.tablet = () => true;
      await setUpServices();
      DeviceService.tablet = () => true;
      expect((await locator<DeviceService>().describe()).name, contains('tablet'));
    });
  });

  group('comparing the codes', () {
    late FakeRelay relay;
    late OcDatabase main, tab;
    setUp(() {
      relay = FakeRelay();
      main = memoryDb();
      tab = memoryDb();
    });
    tearDown(() async {
      await main.close();
      await tab.close();
    });

    test('the same code on both pages; approved: said, closed, and no longer asked', () async {
      await asUser(ana, relay: relay, db: main);
      await asUser(ana, relay: relay, db: tab, n: 2);
      final w = LinkWaitingViewModel()..init();
      await locator<DevicesService>().waitsHere();
      await until(() => w.groups.isNotEmpty);
      expect(w.groups, hasLength(6));
      final code = w.groups;
      w.dispose();

      final x = await asUser(ana, relay: relay, db: main, configure: (s) => s
        ..on('/chat-api/security', (_) => {'email': 'ana@oddsclub.test', 'twoStep': false})
        ..on('/chat-api/devices', (_) => list([tablet(relay)])));
      final m = LinkApproveViewModel(id: 'dev-2')..init();
      await until(() => m.groups.isNotEmpty);
      expect(m.name, 'Android tablet');
      expect(m.groups, code);
      await m.approve();
      expect(relay.keys['$ana.2']!.linkSig, isNotNull);
      expect(locator<ToastService>().last, t('app.devices.approved', {'device': 'Android tablet'}));
      expect(x.server.paths, contains('/chat-api/device-approve'));
      expect(nav().log.last, startsWith('back'));
      m.dispose();
    });

    test('"Not the same, or not me": that device is signed out, nothing is signed', () async {
      await asUser(ana, relay: relay, db: main);
      await asUser(ana, relay: relay, db: tab, n: 2);
      final x = await asUser(ana, relay: relay, db: main, configure: (s) => s
        ..on('/chat-api/security', (_) => {'email': 'ana@oddsclub.test', 'twoStep': false})
        ..on('/chat-api/devices', (_) => list([tablet(relay)]))
        ..on('/chat-api/device-remove', (_) => {}));
      final m = LinkApproveViewModel(id: 'dev-2')..init();
      await until(() => m.groups.isNotEmpty);
      expect(m.groups, hasLength(6));
      await m.refuse();
      expect(x.server.calls.lastWhere((c) => c.$1 == '/chat-api/device-remove').$2, {'id': 'dev-2'});
      expect(x.server.paths, isNot(contains('/chat-api/device-approve')));
      expect(relay.keys['$ana.2']!.linkSig, isNull);
      m.dispose();
    });

    test('its keys changed while the codes were compared: not approved, the new code is shown', () async {
      await asUser(ana, relay: relay, db: main);
      await asUser(ana, relay: relay, db: tab, n: 2);
      final old = relay.keys['$ana.2']!.identityKey;
      await asUser(ana, relay: relay, db: main, configure: (s) => s
        ..on('/chat-api/security', (_) => {'email': 'ana@oddsclub.test', 'twoStep': false})
        ..on('/chat-api/devices', (_) => list([tablet(relay)])));
      final m = LinkApproveViewModel(id: 'dev-2')..init();
      await until(() => m.groups.isNotEmpty);
      final code = m.groups;
      relay.keys['$ana.2']!.identityKey = relay.keys[ana]!.identityKey;   // (any other key)
      await m.approve();
      await until(() => m.groups.isNotEmpty);
      expect(relay.keys['$ana.2']!.linkSig, isNull);
      expect(relay.keys['$ana.2']!.identityKey, isNot(old));
      expect(m.groups, hasLength(6));
      expect(m.groups, isNot(code));
      expect(nav().log, isNot(contains(startsWith('back'))));
      m.dispose();
    });

    test('its keys are not there yet: no approve button to press; nothing waits any more: the page closes', () async {
      var others = [{...tablet(relay), 'identityKey': null}];
      await asUser(ana, relay: relay, db: main, configure: (s) => s
        ..on('/chat-api/security', (_) => {'email': 'ana@oddsclub.test', 'twoStep': false})
        ..on('/chat-api/devices', (_) => list(others)));
      final m = LinkApproveViewModel(id: 'dev-2')..init();
      await until(() => m.name.isNotEmpty);
      expect(m.name, 'Android tablet');
      expect(m.groups, isEmpty);
      await m.approve();
      expect(locator<ToastService>().last, isNull);
      others = [];
      await m.load();
      expect(nav().log.last, startsWith('back'));
      m.dispose();
    });

    test('signed out from the main phone while waiting: the start page, not the chats', () async {
      await asUser(ana, relay: relay, db: main);
      final x = await asUser(ana, relay: relay, db: tab, n: 2);
      locator<SecurityService>().attach();
      await locator<DevicesService>().waitsHere();
      final w = LinkWaitingViewModel()..init();
      await soon();
      x.live.emit({'type': 'signedOut', 'reason': 'removed', 'device': {'name': 'Pixel 8', 'platform': 'android'}});
      await until(() => nav().last == 'clear ${Routes.welcomeView}');
      expect(locator<SessionService>().signedIn, isFalse);
      expect(nav().log, isNot(contains('clear ${Routes.chatListView}')));
      expect(nav().last, 'clear ${Routes.welcomeView}');
      expect(locator<ToastService>().last, t('app.devices.outByMain'));
      expect(await E2eeRepository(tab).text('unapproved'), isNot('1'), reason: 'nothing of the account is left');
      w.dispose();
    });
  });

  group('on the main phone', () {
    late FakeRelay relay;
    late OcDatabase main, tab;
    setUp(() async {
      relay = FakeRelay();
      main = memoryDb();
      tab = memoryDb();
      await asUser(ana, relay: relay, db: main);
      await asUser(ana, relay: relay, db: tab, n: 2);
    });
    tearDown(() async {
      await main.close();
      await tab.close();
    });
    void serve(FakeServer s, {required bool waiting}) => s
      ..on('/chat-api/security', (_) => {'email': 'ana@oddsclub.test', 'twoStep': false})
      ..on('/chat-api/devices', (_) => list([tablet(relay, waiting: waiting)]))
      ..on('/chat-api/device-remove', (_) => {});

    test('Security: a waiting device opens the code; an approved one is signed out after a question', () async {
      var x = await asUser(ana, relay: relay, db: main, configure: (s) => serve(s, waiting: true));
      var m = SecurityViewModel();
      await m.load();
      expect(m.otherTitle(m.others.single), 'Android tablet · 1.0.2');
      expect(m.otherLine(m.others.single), t('app.devices.toApprove'));
      await m.other(m.others.single);
      expect(nav().last, 'push ${Routes.linkApproveView}');

      x = await asUser(ana, relay: relay, db: main, configure: (s) => serve(s, waiting: false));
      m = SecurityViewModel();
      await m.load();
      expect(m.otherLine(m.others.single), contains('Signed in'));
      await m.other(m.others.single);   // (the question is closed)
      expect(FakeDialogs.of().shown, contains(t('app.devices.outTitle', {'device': 'Android tablet'})));
      expect(x.server.paths, isNot(contains('/chat-api/device-remove')));
      FakeDialogs.of().answers.add(true);
      await m.other(m.others.single);
      expect(x.server.calls.lastWhere((c) => c.$1 == '/chat-api/device-remove').$2, {'id': 'dev-2'});
    });

    test('signing out here asks first: the others go too', () async {
      relay.keys['$ana.2']!.linkSig = 'AA==';
      final x = await asUser(ana, relay: relay, db: main, configure: (s) => serve(s, waiting: false));
      // (approved properly, so that it counts)
      relay.keys['$ana.2']!.linkSig = null;
      await locator<E2eeService>().approve(id: 'dev-2', n: 2, identityKey: relay.keys['$ana.2']!.identityKey!);
      expect(locator<DevicesService>().several, isTrue);
      await AccountViewModel().signOut();
      expect(FakeDialogs.of().shown, contains(t('app.devices.leaveTitle')));
      expect(locator<SessionService>().signedIn, isTrue);
      expect(x.server.paths, isNot(contains('/chat-api/logout')));
    });

    test('on the linked device: no backup of its own, no list to change', () async {
      await asUser(ana, relay: relay, db: tab, n: 2, configure: (s) => serve(s, waiting: false));
      expect(BackupViewModel().linked, isTrue);
      expect(SecurityViewModel().linked, isTrue);
    });
  });

  group('calls', () {
    Future<({FakeServer server, FakeLive live, CallService calls})> rings() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      s.server
        ..on('/chat-api/calls', (_) => {'calls': [], 'more': false, 'profiles': <String, Object?>{}})
        ..on('/chat-api/ice', (_) => {'iceServers': <Object?>[]})
        ..on('/chat-api/call-ring', (_) => {})
        ..on('/chat-api/call-ice', (_) => {})
        ..on('/chat-api/call-end', (_) => {'status': 'ended', 'duration': 0})
        ..on('/chat-api/call-answer', (_) => {'iceServers': []})
        ..on('/chat-api/call-get', (_) => {'call': {'id': 'k2', 'with': ben, 'out': false, 'kind': 'voice', 'status': 'ringing', 'at': 1, 'duration': 0}, 'sdp': 'v=0 their offer', 'candidates': <Object?>[], 'iceServers': <Object?>[], 'profiles': <String, Object?>{}});
      final calls = CallService(engine: FakeEngine.new)..attach();
      s.live.emit({'type': 'call', 'id': 'k2', 'from': ben, 'kind': 'voice', 'sdp': 'v=0 their offer', 'at': 1});
      await pumpEventQueue();
      expect(calls.current!.phase, OcCallPhase.incoming);
      return (server: s.server, live: s.live, calls: calls);
    }

    test('answered on my other device: it stops ringing here, and the server is told nothing', () async {
      final x = await rings();
      x.live.emit({'type': 'callTaken', 'id': 'other'});
      await pumpEventQueue();
      expect(x.calls.current!.phase, OcCallPhase.incoming, reason: 'another call');
      x.live.emit({'type': 'callTaken', 'id': 'k2'});
      await pumpEventQueue();
      expect(x.calls.current!.phase, OcCallPhase.ended);
      expect(x.server.paths, isNot(contains('/chat-api/call-end')));
    });

    test('answered here: the news of it does not end the call', () async {
      final x = await rings();
      await x.calls.accept();
      x.live.emit({'type': 'callTaken', 'id': 'k2'});
      await pumpEventQueue();
      expect(x.calls.current!.phase, OcCallPhase.connecting);
      await x.calls.hangUp();
    });
  });

  testWidgets('the new pages build in every style, light and night, small and with big text, with the server texts', (tester) async {
    final relay = FakeRelay();
    late OcDatabase main, tab;
    await tester.runAsync(() async {
      main = memoryDb();
      tab = memoryDb();
      await asUser(ana, relay: relay, db: main);
      await asUser(ana, relay: relay, db: tab, n: 2);
      await asUser(ana, relay: relay, db: main, configure: (s) => s
        ..on('/chat-api/security', (_) => {'email': 'ana@oddsclub.test', 'twoStep': false})
        ..on('/chat-api/devices', (_) => list([tablet(relay)])));
    });
    addTearDown(tester.view.reset);
    for (final (size, scale) in [(const Size(390, 844), 1.0), (const Size(320, 568), 1.6)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      for (final style in OcStyle.values) {
        for (final linking in [OcLinking.waiting, OcLinking.no]) {
          if (linking == OcLinking.waiting) locator<DevicesService>().wait();
          for (final page in [const SignInDevicesView(), if (linking == OcLinking.waiting) const LinkWaitingView(), const LinkApproveView(id: 'dev-2'), const SecurityView()]) {
            await tester.pumpWidget(MediaQuery(
              data: MediaQueryData(size: size, disableAnimations: true, textScaler: TextScaler.linear(scale)),
              child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: page),
            ));
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '${style.id} ${page.runtimeType} $size');
            expect(find.textContaining(RegExp(r'app\.devices|\{\w+\}')), findsNothing, reason: '${page.runtimeType}');
          }
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await main.close();
      await tab.close();
    });
  });
}
