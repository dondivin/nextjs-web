import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/security_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/start_service.dart';
import 'package:oddsclub/services/toast_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/account/account_viewmodel.dart';
import 'package:oddsclub/ui/views/security/security_view.dart';
import 'package:oddsclub/ui/views/security/security_viewmodel.dart';
import 'package:oddsclub/ui/views/two_step/two_step_view.dart';
import 'package:oddsclub/ui/views/two_step/two_step_viewmodel.dart';

import '../helpers/oc_test_services.dart';

String t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);

final _signedIn = DateTime(2026, 12, 1, 8, 5);
final _earlier = DateTime(2026, 11, 20, 21, 40);

Map<String, Object?> devicesAnswer() => {
      'current': {'id': 'dev-here-1', 'name': 'Android phone', 'platform': 'android', 'app': '1.0.0', 'signedInAt': _signedIn.millisecondsSinceEpoch, 'lastSeenAt': _signedIn.millisecondsSinceEpoch, 'active': true},
      'others': <Object?>[],
      'max': 2,
      'history': [
        {'id': 'dev-old-1', 'name': 'iPhone', 'platform': 'ios', 'signedInAt': 1, 'signedOutAt': _earlier.millisecondsSinceEpoch, 'endReason': 'replaced', 'active': false},
        {'id': 'web-1', 'name': 'Website', 'platform': 'web', 'signedInAt': 1, 'signedOutAt': _earlier.millisecondsSinceEpoch, 'endReason': 'signout', 'active': false},
      ],
    };

/// signed in, the account as [security] says (two-step on / off, a removal pending)
Future<({FakeServer server, FakeNavigation nav, FakeLive live})> member({bool twoStep = false, String? hint, int? resetAt}) async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  s.server.on('/chat-api/security', (_) => {'email': 'ana@oddsclub.test', 'twoStep': twoStep, 'hint': hint, 'resetAt': resetAt});
  s.server.on('/chat-api/devices', (_) => devicesAnswer());
  return s;
}

void main() {
  test('Account → Security', () async {
    final s = await member();
    AccountViewModel().securityScreen();
    expect(s.nav.last, 'push ${Routes.securityView}');
  });

  test('J10: two-step off; this phone and since when; earlier devices and how they ended', () async {
    await member();
    final m = SecurityViewModel();
    expect(m.loaded, isFalse);
    await m.load();
    expect(m.twoStep, isFalse);
    expect(m.twoStepValue, t('app.security.off'));
    expect(m.hint, isNull);
    expect(m.resetNotice, isNull);
    expect(m.deviceTitle(m.current!), 'Android phone · 1.0.0');
    expect(m.deviceLine(m.current!, here: true), t('app.security.thisPhone', {'date': '1/12/2026 08:05'}));
    expect([for (final d in m.earlier) m.deviceLine(d)], [
      t('app.security.endReplaced', {'date': '20/11/2026 21:40'}),
      t('app.security.endSignout', {'date': '20/11/2026 21:40'}),
    ]);
    expect([for (final d in m.earlier) m.isPhone(d)], [true, false]);
  });

  test('J10: a removal pending ("forgot it" elsewhere) → "it wasn\'t me" stops it', () async {
    final at = DateTime(2026, 12, 22, 9, 30);
    final s = await member(twoStep: true, hint: 'my dog', resetAt: at.millisecondsSinceEpoch);
    final m = SecurityViewModel();
    await m.load();
    expect(m.twoStepValue, t('app.security.on'));
    expect(m.hint, t('auth.twoStepHint', {'hint': 'my dog'}));
    expect(m.resetNotice, t('app.security.resetPending', {'date': '22/12/2026 09:30'}));
    s.server.on('/chat-api/two-step-reset-cancel', (_) => {'resetAt': null});
    await m.stopReset();
    expect(s.server.paths.last, '/chat-api/two-step-reset-cancel');
    expect(m.resetNotice, isNull);
    expect(m.twoStep, isTrue);
    expect(locator<ToastService>().last, t('app.security.resetStopped'));
  });

  test('J10 offline: the offline words, no spinner left', () async {
    final s = await member();
    s.server.fail('/chat-api/security', 0, 'offline');
    final m = SecurityViewModel();
    await m.load();
    expect(m.loadError, t('chat.offline'));
    expect(m.isBusy, isFalse);
  });

  test('J10b turn on: checked on the phone first; then the password and hint; back, and shown on', () async {
    final s = await member();
    await locator<SecurityService>().load();
    final m = TwoStepViewModel();
    expect(m.on, isFalse);
    m
      ..field('password').text = 'short'
      ..field('repeat').text = 'other';
    await m.save();
    expect(m.errors['password'], t('auth.err.password'));
    expect(m.errors['repeat'], t('app.twoStep.err.repeat'));
    m
      ..field('password').text = 'rex-2026!'
      ..field('repeat').text = 'rex-2026!'
      ..field('hint').text = 'it is REX-2026! of course';
    await m.save();
    expect(m.errors['hint'], t('auth.err.hint'));
    expect(s.server.paths, isNot(contains('/chat-api/two-step-set')));

    s.server.on('/chat-api/two-step-set', (b) => {'twoStep': true, 'hint': b['hint']});
    m.field('hint').text = '  my dog ';
    await m.save();
    expect(s.server.calls.last.$2, {'password': 'rex-2026!', 'hint': 'my dog'});
    expect(locator<SecurityService>().state?.twoStep, isTrue);
    expect(locator<SecurityService>().state?.hint, 'my dog');
    expect(locator<ToastService>().last, t('app.twoStep.saved'));
    expect(s.nav.last, startsWith('back'));
    expect(m.value('password'), isEmpty);
  });

  test('J10b change: the current password is needed; a wrong one is said under it', () async {
    final s = await member(twoStep: true, hint: 'my dog');
    await locator<SecurityService>().load();
    final m = TwoStepViewModel();
    expect(m.on, isTrue);
    m
      ..field('password').text = 'new-pass-1'
      ..field('repeat').text = 'new-pass-1';
    await m.save();
    expect(m.errors['current'], t('app.twoStep.err.current'));
    s.server.fail('/chat-api/two-step-set', 400, t('auth.err.twoStep'));
    m.field('current').text = 'nope';
    await m.save();
    expect(m.errors['current'], t('auth.err.twoStep'));
    s.server.on('/chat-api/two-step-set', (b) => {'twoStep': true, 'hint': null});
    m.field('current').text = 'rex-2026!';
    await m.save();
    expect(s.server.calls.last.$2, {'password': 'new-pass-1', 'current': 'rex-2026!'});
    expect(locator<ToastService>().last, t('app.twoStep.changed'));
  });

  test('J10b turn off: the current password, then a confirmation; cancelled = nothing sent', () async {
    final s = await member(twoStep: true);
    await locator<SecurityService>().load();
    final m = TwoStepViewModel();
    await m.turnOff();
    expect(m.errors['current'], t('app.twoStep.err.current'));
    m.field('current').text = 'rex-2026!';
    await m.turnOff();   // (dialog closed)
    expect(FakeDialogs.of().shown.last, t('app.twoStep.offConfirm'));
    expect(s.server.paths, isNot(contains('/chat-api/two-step-off')));
    s.server.on('/chat-api/two-step-off', (_) => {'twoStep': false});
    FakeDialogs.of().answers.add(true);
    await m.turnOff();
    expect(s.server.paths.last, '/chat-api/two-step-off');
    expect(s.server.calls.last.$2, {'current': 'rex-2026!'});
    expect(locator<SecurityService>().state?.twoStep, isFalse);
    expect(locator<ToastService>().last, t('app.twoStep.turnedOff'));
  });

  test('signing out forgets what Security showed', () async {
    await member(twoStep: true);
    await locator<SecurityService>().load();
    await locator<StartService>().signedOut();
    expect(locator<SecurityService>().state, isNull);
    expect(locator<SecurityService>().devices, isNull);
  });

  testWidgets('Security and two-step password build in every style', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => member(twoStep: true, hint: 'my dog', resetAt: DateTime(2026, 12, 22).millisecondsSinceEpoch));
    for (final style in OcStyle.values) {
      for (final page in const [SecurityView(), TwoStepView()]) {
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
          child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: page),
        ));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '${style.id} ${page.runtimeType}');
        expect(find.textContaining(RegExp(r'^(app|auth)\.')), findsNothing);
      }
    }
    await tester.pumpWidget(MaterialApp(home: const SecurityView()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(find.text('Android phone · 1.0.0'), findsOneWidget);
    expect(find.text(t('app.security.resetStop')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
