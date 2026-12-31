import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/deep_link_service.dart';
import 'package:talkbie/services/security_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/ui/views/sign_in/sign_in_viewmodel.dart';
import 'package:talkbie/ui/views/sign_in_code/sign_in_code_viewmodel.dart';
import 'package:talkbie/ui/views/sign_in_password/sign_in_password_viewmodel.dart';
import 'package:talkbie/ui/views/sign_up/sign_up_viewmodel.dart';

import '../helpers/oc_test_services.dart';

String t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);

final _in10 = DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch;

/// `auth-start`: the code by email (or on another device)
Map<String, Object?> started({bool device = false}) => {
      'ok': true,
      'id': 'ch1',
      'token': 'sec1',
      'via': device ? 'device' : 'email',
      'email': 'a***@talkbie.test',
      'expiresAt': _in10,
      'resendIn': 60,
      if (device) 'device': {'name': 'Pixel 8', 'platform': 'android'},
    };

/// signed out, a code asked for ana@: the code screen open
Future<({FakeServer server, FakeNavigation nav, FakeLive live, SignInCodeViewModel code})> codeAsked({bool device = false}) async {
  final s = await setUpServices();
  await locator<ConfigService>().load();
  s.server.on('/chat-api/auth-start', (_) => started(device: device));
  final m = SignInViewModel()..field('email').text = ' Ana@Talkbie.test ';
  await m.sendCode();
  return (server: s.server, nav: s.nav, live: s.live, code: SignInCodeViewModel());
}

void main() {
  group('start (A1)', () {
    test('signed out, no reset → Welcome; no stream (the app has no guests)', () async {
      final s = await setUpServices();
      await locator<StartService>().start();
      expect(s.nav.last, 'clear ${Routes.welcomeView}');
      expect(s.live.starts, 0);
    });

    test('a kept sign-in → home', () async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 'tok', OcStorageKeys.name: 'Ana', OcStorageKeys.tokenExp: '${DateTime.now().add(const Duration(days: 20)).millisecondsSinceEpoch ~/ 1000}'});
      await locator<StartService>().start();
      expect(locator<SessionService>().name, 'Ana');
      expect(s.nav.last, 'clear ${Routes.chatListView}');
    });

    test('no network and nothing kept → A2n offline', () async {
      final s = await setUpServices(config: false);
      s.server.on('/chat-api/config', (_) => throw const OcError(status: 0));
      await locator<StartService>().start();
      expect(s.nav.last, 'clear ${Routes.chatUnavailableView}');
      expect((s.nav.args.last as ChatUnavailableViewArguments).offline, isTrue);
    });
  });


  group('sign in by code (A4, A4c)', () {
    test('the email is checked first; then auth-start with this phone, and the code screen', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      final m = SignInViewModel()..field('email').text = 'ana@x';
      await m.sendCode();
      expect(m.errors['email'], t('auth.err.email'));
      expect(s.server.paths, isNot(contains('/chat-api/auth-start')));
      s.server.on('/chat-api/auth-start', (_) => started());
      m.field('email').text = ' Ana@Talkbie.test ';
      await m.sendCode();
      final body = s.server.calls.last.$2;
      expect(body['email'], 'ana@talkbie.test');
      final device = body['device'] as Map;
      expect((device['name'], device['platform'], device['app']), ('Android phone', 'android', '1.0.0'));
      expect(device['id'], matches(RegExp(r'^[A-Za-z0-9_-]{8,64}$')));
      expect(s.nav.last, 'push ${Routes.signInCodeView}');
      // the same id next time (made once per install)
      await m.sendCode();
      expect((s.server.calls.last.$2['device'] as Map)['id'], device['id']);
    });

    test('code by email: the address shown; 6 digits typed → sent by themselves → signed in, home', () async {
      final x = await codeAsked();
      expect(x.code.intro, t('auth.codeIntroEmail', {'email': 'ana@talkbie.test'}));
      expect(x.code.onOtherDevice, isFalse);
      expect(x.code.resendIn, inInclusiveRange(59, 60));
      x.server.on('/chat-api/auth-verify', (b) => {'ok': true, 'next': 'done', ...session('Ana Test')});
      x.code.field('code').text = '123456';
      x.code.typed('123456');
      await pumpEventQueue();
      expect(x.server.calls.lastWhere((c) => c.$1 == '/chat-api/auth-verify').$2, {'id': 'ch1', 'token': 'sec1', 'code': '123456'});
      expect(locator<SessionService>().token, 'tok-Ana Test');
      expect(locator<SessionService>().flow, isNull);
      expect(locator<PageNoteService>().last, isNull, reason: 'home itself says it worked');
      expect(x.live.starts, 1);
      expect(x.nav.last, 'clear ${Routes.chatListView}');
      x.code.dispose();
    });

    test('a wrong code: the server\'s words; fewer than 6 digits: not sent', () async {
      final x = await codeAsked();
      x.code.field('code').text = '12';
      await x.code.verify();
      expect(x.code.errors['code'], t('auth.err.codeFormat'));
      expect(x.server.paths, isNot(contains('/chat-api/auth-verify')));
      x.server.fail('/chat-api/auth-verify', 400, 'Wrong code. 4 tries left.');
      x.code.field('code').text = '000000';
      await x.code.verify();
      expect(x.code.notice, 'Wrong code. 4 tries left.');
      expect(x.code.errors['code'], 'Wrong code. 4 tries left.', reason: 'the error shows under the code field, with the red ring');
      expect(locator<SessionService>().signedIn, isFalse);
      x.code.dispose();
    });

    test('code on the other device: its name shown; "send it by email" switches; a new code after the wait', () async {
      final x = await codeAsked(device: true);
      expect(x.code.intro, t('auth.codeIntroDevice', {'device': 'Pixel 8'}));
      expect(x.code.onOtherDevice, isTrue);
      x.server.on('/chat-api/auth-resend', (b) => {'ok': true, 'via': 'email', 'email': 'a***@talkbie.test', 'expiresAt': _in10, 'resendIn': 0});
      await x.code.byEmail();
      expect(x.server.calls.last.$2, {'id': 'ch1', 'token': 'sec1', 'via': 'email'});
      expect(x.code.onOtherDevice, isFalse);
      expect(x.code.resendIn, 0);
      await x.code.resend();
      expect(x.server.calls.last.$2, {'id': 'ch1', 'token': 'sec1'});
      expect(x.code.resendLabel, t('auth.codeSent'), reason: 'the button itself says it');
      expect(locator<PageNoteService>().last, isNull);
      x.code.dispose();
    });

    test('"use another email" drops the sign-in here and goes back', () async {
      final x = await codeAsked();
      x.code.otherEmail();
      expect(locator<SessionService>().flow, isNull);
      expect(x.nav.last, startsWith('back'));
      x.code.dispose();
    });

    test('the sign-in link of the email opened on this phone signs in; with no sign-in here: type the code', () async {
      final x = await codeAsked();
      x.server.on('/chat-api/auth-verify', (b) => {'ok': true, 'next': 'done', ...session('Ana Test')});
      locator<DeepLinkService>().handle(Uri.parse('https://talkbie.test/signin#ch1.secret'));
      await pumpEventQueue();
      expect(x.server.calls.lastWhere((c) => c.$1 == '/chat-api/auth-verify').$2, {'id': 'ch1', 'token': 'sec1', 'link': 'https://talkbie.test/signin#ch1.secret'});
      expect(x.nav.last, 'clear ${Routes.chatListView}');
      x.code.dispose();
      locator<DeepLinkService>().handle(Uri.parse('https://talkbie.test/signin#other.link'));
      expect(locator<PageNoteService>().last, t('auth.linkElsewhere'));
      final calls = x.server.calls.length;
      locator<DeepLinkService>().handle(Uri.parse('https://talkbie.test/en/chat/join-abc'));
      expect(x.server.calls.length, calls, reason: 'other links are not sign-in links');
    });

    test('two-step password: asked after the code, with its hint; right → home; "forgot it?" says when it goes', () async {
      final x = await codeAsked();
      x.server.on('/chat-api/auth-verify', (_) => {'ok': true, 'next': 'password', 'hint': 'my dog'});
      x.code.field('code').text = '123456';
      await x.code.verify();
      expect(x.nav.last, 'push ${Routes.signInPasswordView}');
      final p = SignInPasswordViewModel();
      expect(p.hint, t('auth.twoStepHint', {'hint': 'my dog'}));
      final at = DateTime(2026, 12, 22, 9, 30);
      x.server.on('/chat-api/auth-password-forgot', (_) => {'ok': true, 'resetAt': at.millisecondsSinceEpoch});
      await p.forgot();
      expect(FakeDialogs.of().shown.last, t('auth.twoStepForgotAsk'));
      expect(p.info, isNull, reason: 'cancelled: nothing asked of the server');
      expect(x.server.calls.where((c) => '$c'.contains('auth-password-forgot')), isEmpty);
      FakeDialogs.of().answers.add(true);
      await p.forgot();
      expect(SignInPasswordViewModel().info, p.info, reason: 'still said on the page opened again');
      expect(p.info, t('auth.twoStepForgotDone', {'date': '22/12/2026 09:30'}));
      x.server.fail('/chat-api/auth-password', 400, 'Wrong password.');
      p.field('password').text = 'nope';
      await p.submitPassword();
      expect(p.notice, 'Wrong password.');
      x.server.on('/chat-api/auth-password', (b) => {'ok': true, 'next': 'done', ...session('Ana Test')});
      p.field('password').text = 'rex2026';
      await p.submitPassword();
      expect(x.server.calls.lastWhere((c) => c.$1 == '/chat-api/auth-password').$2, {'id': 'ch1', 'token': 'sec1', 'password': 'rex2026'});
      expect(x.nav.last, 'clear ${Routes.chatListView}');
      x.code.dispose();
    });

    test('an answer the app cannot read → the generic error, not a stuck button', () async {
      final x = await codeAsked();
      x.server.on('/chat-api/auth-verify', (_) => {'ok': true});   // no next
      x.code.field('code').text = '123456';
      await x.code.verify();
      expect(x.code.notice, t('auth.err.generic'));
      expect(x.code.isBusy, isFalse);
      x.code.dispose();
    });
  });

  group('a new account (A5, after the code)', () {
    Future<({FakeServer server, FakeNavigation nav, FakeLive live, SignInCodeViewModel code})> newEmail() async {
      final x = await codeAsked();
      x.server.on('/chat-api/auth-verify', (_) => {'ok': true, 'next': 'name'});
      x.code.field('code').text = '123456';
      await x.code.verify();
      expect(x.nav.last, 'push ${Routes.signUpView}');
      return x;
    }

    test('the 18+ box is required; a taken name goes under the name field', () async {
      final x = await newEmail();
      final m = SignUpViewModel()..field('name').text = 'Dan';
      expect(m.email, 'ana@talkbie.test');
      await m.create();
      expect(m.errors['agree'], t('app.err.agree'));
      expect(x.server.paths, isNot(contains('/chat-api/auth-name')));
      x.server.fail('/chat-api/auth-name', 400, t('auth.err.nameTaken'));
      m
        ..field('name').text = 'Ana Test'
        ..setAgreed(true);
      await m.create();
      expect(m.errors['name'], t('auth.err.nameTaken'));
      m.field('name').text = 'Ana Two';
      expect(m.errors['name'], isNull);
      x.code.dispose();
    });

    test('the name step taking too long is not shown under the name: said by the page of the first step', () async {
      final x = await newEmail();
      x.server.fail('/chat-api/auth-name', 410, t('auth.err.expiredStep'));
      final m = SignUpViewModel()
        ..field('name').text = 'Dan'
        ..setAgreed(true);
      await m.create();
      expect(m.errors['name'], isNull);
      expect(locator<SessionService>().flow, isNull, reason: 'the old code is forgotten');
      expect(x.nav.last, startsWith('popUntil'));
      expect(locator<PageNoteService>().last, t('auth.err.expiredStep'));
      x.code.dispose();
    });

    test('the @username follows the name until it is typed over; shuffle gives another; about is sent', () async {
      final x = await newEmail();
      x.server.on('/chat-api/auth-name', (_) => {'ok': true, 'next': 'done', 'isNew': true, ...session('Dan K')});
      x.server.on('/chat-api/rules', (_) => {'ok': true});
      final m = SignUpViewModel()..field('name').text = 'Dan';
      final first = m.value('username');
      expect(first, matches(RegExp(r'^dan_[0-9]{3}$')));
      m.field('name').text = 'Dan Kay';
      expect(m.value('username'), 'dan_kay_${first.split('_').last}', reason: 'same digits while typing');
      m.suggest();
      expect(m.value('username'), startsWith('dan_kay_'));
      m.field('username').text = 'dk';
      m.field('name').text = 'Dan Kayode';
      expect(m.value('username'), 'dk', reason: 'typed by the person: left alone');
      m
        ..field('username').text = 'dan_k'
        ..field('about').text = ' Hi '
        ..setAgreed(true);
      await m.create();
      final body = x.server.calls.firstWhere((c) => c.$1 == '/chat-api/auth-name').$2;
      expect(body['username'], 'dan_k');
      expect(body['about'], 'Hi');
      x.code.dispose();
    });

    test('a badly typed @username is said under its field before anything is sent', () async {
      final x = await newEmail();
      final m = SignUpViewModel()
        ..field('name').text = 'Dan'
        ..field('username').text = 'd!'
        ..setAgreed(true);
      await m.create();
      expect(m.errors['username'], locator<ConfigService>().t('auth.err.handle'));
      expect(x.server.paths, isNot(contains('/chat-api/auth-name')));
      x.code.dispose();
    });

    test('success: the name and colours, rules accepted, home', () async {
      final x = await newEmail();
      x.server.on('/chat-api/auth-name', (_) => {'ok': true, 'next': 'done', 'isNew': true, ...session('Dan K')});
      x.server.on('/chat-api/rules', (_) => {'ok': true});
      final m = SignUpViewModel()
        ..field('name').text = '  Dan   K '
        ..setAgreed(true);
      await m.create();
      final body = x.server.calls.firstWhere((c) => c.$1 == '/chat-api/auth-name').$2;
      expect(body, {'id': 'ch1', 'token': 'sec1', 'name': 'Dan K', 'username': m.value('username'), 'gradient': m.gradient});
      expect(m.value('username'), matches(RegExp(r'^dan_k_[0-9]{3}$')), reason: 'a ready-made @username from the name');
      expect(x.server.paths, containsAllInOrder(['/chat-api/auth-name', '/chat-api/rules']));
      expect(locator<SessionService>().name, 'Dan K');
      expect(x.nav.last, 'clear ${Routes.chatListView}');
      x.code.dispose();
    });
  });

  group('on the phone signed in (security)', () {
    Future<({FakeServer server, FakeNavigation nav, FakeLive live})> signedIn() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 'tok', OcStorageKeys.name: 'Ana', OcStorageKeys.tokenExp: '${DateTime.now().add(const Duration(days: 20)).millisecondsSinceEpoch ~/ 1000}'});
      await locator<StartService>().start();
      return s;
    }

    test('a code asked for this account elsewhere: shown; "It wasn\'t me" refuses it', () async {
      final s = await signedIn();
      s.server.on('/chat-api/auth-deny', (_) => {'ok': true});
      final dialogs = FakeDialogs.of()..answers.add(true);
      s.live.emit({'type': 'authCode', 'id': 'ch9', 'code': '481516', 'device': {'name': 'Pixel 8', 'platform': 'android'}, 'at': 1, 'expiresAt': _in10});
      await pumpEventQueue();
      expect(dialogs.shown.last, t('auth.codeRequestTitle', {'device': 'Pixel 8'}));
      expect((s.server.calls.last.$1, s.server.calls.last.$2['id']), ('/chat-api/auth-deny', 'ch9'));
      expect(locator<PageNoteService>().last, t('auth.denied'));
      // closed without refusing: nothing sent
      final calls = s.server.calls.length;
      s.live.emit({'type': 'authCode', 'id': 'ch10', 'code': '111111', 'device': {'name': 'Pixel 8'}, 'at': 1, 'expiresAt': _in10});
      await pumpEventQueue();
      expect(s.server.calls.length, calls);
      expect(locator<SecurityService>(), isNotNull);
    });

    test('signed in on another device: signed out here at once, and told why', () async {
      final s = await signedIn();
      expect(s.nav.last, 'clear ${Routes.chatListView}');
      s.live.emit({'type': 'signedOut', 'reason': 'replaced', 'device': {'name': 'Pixel 8', 'platform': 'android'}});
      for (var i = 0; i < 200 && s.nav.last != 'clear ${Routes.welcomeView}'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));   // (a busy computer takes longer)
      }
      expect(locator<SessionService>().signedIn, isFalse);
      expect(locator<PageNoteService>().last, t('auth.replaced', {'device': 'Pixel 8'}));
      expect(s.nav.last, 'clear ${Routes.welcomeView}');
      expect(s.live.stops, 1);
      expect(s.server.paths, isNot(contains('/chat-api/logout')), reason: 'the token already stopped working');
    });
  });

  test('server errors without network: the offline words', () async {
    final s = await setUpServices();
    await locator<ConfigService>().load();
    s.server.fail('/chat-api/auth-start', 0, 'offline');
    final m = SignInViewModel()..field('email').text = 'ana@talkbie.test';
    await m.sendCode();
    expect(m.notice, t('chat.offline'));
    expect(s.nav.last, isNot('push ${Routes.signInCodeView}'));
    expect(const OcError(status: 0).offline, isTrue);
  });
}
