import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/models/pending_reset.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/start_service.dart';
import 'package:oddsclub/services/storage_service.dart';
import 'package:oddsclub/services/toast_service.dart';
import 'package:oddsclub/ui/views/forgot_password/forgot_password_viewmodel.dart';
import 'package:oddsclub/ui/views/new_password/new_password_viewmodel.dart';
import 'package:oddsclub/ui/views/reset_status/reset_status_viewmodel.dart';
import 'package:oddsclub/ui/views/sign_in/sign_in_viewmodel.dart';
import 'package:oddsclub/ui/views/sign_up/sign_up_viewmodel.dart';

import '../helpers/oc_test_services.dart';

String t(String key) => locator<ConfigService>().t(key);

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

    test('a reset waiting on this phone → A7; approved → A8', () async {
      final reset = PendingReset(id: 'r1', secret: 's1', email: 'ana@oddsclub.test', at: DateTime(2026, 12, 13, 20, 14)).encode();
      var s = await setUpServices(secrets: {OcStorageKeys.reset: reset});
      s.server.on('/chat-api/reset-status', (_) => {'ok': true, 'status': 'pending', 'email': 'ana@oddsclub.test'});
      await locator<StartService>().start();
      expect(s.nav.last, 'push ${Routes.resetStatusView}');

      s = await setUpServices(secrets: {OcStorageKeys.reset: reset});
      s.server.on('/chat-api/reset-status', (_) => {'ok': true, 'status': 'approved', 'email': 'ana@oddsclub.test'});
      await locator<StartService>().start();
      expect(s.nav.last, 'push ${Routes.newPasswordView}');
    });
  });

  group('sign in (A4)', () {
    test('checks the fields before calling', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      final m = SignInViewModel()..field('email').text = 'ana@x';
      await m.signIn();
      expect(m.errors['email'], t('auth.err.email'));
      expect(m.errors['password'], t('auth.err.password'));
      expect(s.server.paths, isNot(contains('/chat-api/login')));
    });

    test('wrong password: the member error as a notice, after trying the team sign-in', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      s.server.fail('/chat-api/login', 400, t('auth.err.invalid'));
      s.server.fail('/api/users/login', 401, 'The email or password provided is incorrect.');
      final m = SignInViewModel()
        ..field('email').text = 'ana@oddsclub.test'
        ..field('password').text = 'wrongwrong';
      await m.signIn();
      expect(m.notice, t('auth.err.invalid'));
      expect(s.server.paths, containsAllInOrder(['/chat-api/login', '/api/users/login']));
      expect(locator<SessionService>().signedIn, isFalse);
    });

    test('locked: no team try, the message is shown', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      s.server.fail('/chat-api/login', 429, t('auth.err.locked'));
      final m = SignInViewModel()
        ..field('email').text = 'ana@oddsclub.test'
        ..field('password').text = 'whatever1';
      await m.signIn();
      expect(m.notice, t('auth.err.locked'));
      expect(s.server.paths, isNot(contains('/api/users/login')));
    });

    test('success: token kept, welcome toast, stream started, home', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      s.server.on('/chat-api/login', (b) => session('Ana Test'));
      final m = SignInViewModel()
        ..field('email').text = ' Ana@Oddsclub.test '
        ..field('password').text = 'oddsclub-test-1';
      await m.signIn();
      expect(s.server.calls.firstWhere((c) => c.$1 == '/chat-api/login').$2['email'], 'ana@oddsclub.test');
      expect(locator<SessionService>().token, 'tok-Ana Test');
      expect(locator<ToastService>().last, contains('Ana Test'));
      expect(s.live.starts, 1);
      expect(s.nav.last, 'clear ${Routes.chatListView}');
      expect(m.value('password'), isEmpty);
    });

    test('a team account signs in on the same screen', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      s.server.fail('/chat-api/login', 400, t('auth.err.invalid'));
      s.server.on('/api/users/login', (_) => {'message': 'Auth Passed', 'token': 'team-tok', 'exp': 1900000000, 'user': {'id': 'u1', 'email': 'team@oddsclub.test', 'name': 'Team', 'roles': ['moderator']}});
      final m = SignInViewModel()
        ..field('email').text = 'team@oddsclub.test'
        ..field('password').text = 'teampass1';
      await m.signIn();
      expect(locator<SessionService>().team, isTrue);
      expect(s.nav.last, 'clear ${Routes.chatListView}');
    });
  });

  test('an answer the app cannot read → the generic error, not a stuck button', () async {
    final s = await setUpServices();
    await locator<ConfigService>().load();
    s.server.on('/chat-api/login', (_) => {'ok': true});   // no token
    final m = SignInViewModel()
      ..field('email').text = 'ana@oddsclub.test'
      ..field('password').text = 'oddsclub-test-1';
    await m.signIn();
    expect(m.notice, t('auth.err.generic'));
    expect(m.isBusy, isFalse);
  });

  group('create account (A5)', () {
    test('the 18+ box is required', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      final m = SignUpViewModel()
        ..field('name').text = 'Dan'
        ..field('email').text = 'dan@oddsclub.test'
        ..field('password').text = 'longenough';
      await m.create();
      expect(m.errors['agree'], t('app.err.agree'));
      expect(s.server.paths, isNot(contains('/chat-api/signup')));
    });

    test('a taken name goes under the name field', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      s.server.fail('/chat-api/signup', 400, t('auth.err.nameTaken'));
      final m = SignUpViewModel()
        ..field('name').text = 'Ana Test'
        ..field('email').text = 'new@oddsclub.test'
        ..field('password').text = 'longenough'
        ..setAgreed(true);
      await m.create();
      expect(m.errors['name'], t('auth.err.nameTaken'));
      expect(m.notice, isNull);
      // typing in the field clears its error
      m.field('name').text = 'Ana Two';
      expect(m.errors['name'], isNull);
    });

    test('success: signup with the colours, rules accepted, home', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      s.server.on('/chat-api/signup', (_) => session('Dan'));
      s.server.on('/chat-api/rules', (_) => {'ok': true});
      final m = SignUpViewModel()
        ..field('name').text = '  Dan   K '
        ..field('email').text = 'dan@oddsclub.test'
        ..field('password').text = 'longenough'
        ..setAgreed(true);
      await m.create();
      final body = s.server.calls.firstWhere((c) => c.$1 == '/chat-api/signup').$2;
      expect(body['name'], 'Dan K');
      expect(body['gradient'], m.gradient);
      expect(s.server.paths, containsAllInOrder(['/chat-api/signup', '/chat-api/rules']));
      expect(s.nav.last, 'clear ${Routes.chatListView}');
    });
  });

  group('forgot password (A6–A8)', () {
    test('ask → kept on the phone → A7', () async {
      final s = await setUpServices();
      await locator<ConfigService>().load();
      s.server.on('/chat-api/forgot', (_) => {'ok': true, 'id': 'r9', 'token': 'secret9'});
      final m = ForgotPasswordViewModel(email: 'ana@oddsclub.test')..field('note').text = 'new phone';
      await m.send();
      expect(locator<SessionService>().pendingReset?.id, 'r9');
      expect(s.nav.last, 'replace ${Routes.resetStatusView}');
      expect(s.server.calls.last.$2, {'email': 'ana@oddsclub.test', 'note': 'new phone'});
    });

    test('A7: declined → ask again keeps the email; approved → A8', () async {
      final reset = PendingReset(id: 'r1', secret: 's1', email: 'ana@oddsclub.test', at: DateTime(2026, 12, 13, 20, 14)).encode();
      final s = await setUpServices(secrets: {OcStorageKeys.reset: reset});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      var status = 'denied';
      s.server.on('/chat-api/reset-status', (_) => {'ok': true, 'status': status, 'email': 'ana@oddsclub.test'});
      final m = ResetStatusViewModel();
      await m.refresh();
      expect(m.waiting, isFalse);
      expect(m.askedAt, '20:14');
      await m.again();
      expect(locator<SessionService>().pendingReset, isNull);
      expect(s.nav.last, 'replace ${Routes.forgotPasswordView}');
      expect((s.nav.args.last as ForgotPasswordViewArguments).email, 'ana@oddsclub.test');

      await locator<StorageService>().writeSecret(OcStorageKeys.reset, reset);
      await locator<SessionService>().restore();
      status = 'approved';
      final m2 = ResetStatusViewModel();
      await m2.refresh();
      expect(s.nav.last, 'replace ${Routes.newPasswordView}');
      m2.dispose();
    });

    test('A8: both passwords must match; success signs in and forgets the reset', () async {
      final reset = PendingReset(id: 'r1', secret: 's1', email: 'ana@oddsclub.test', at: DateTime.now()).encode();
      final s = await setUpServices(secrets: {OcStorageKeys.reset: reset});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      s.server.on('/chat-api/reset', (_) => session('Ana Test'));
      final m = NewPasswordViewModel()
        ..field('password').text = 'brandnew1'
        ..field('again').text = 'brandnew2';
      await m.save();
      expect(m.errors['again'], t('app.err.noMatch'));
      m.field('again').text = 'brandnew1';
      expect(m.same, isTrue);
      await m.save();
      expect(s.server.calls.last.$2, {'id': 'r1', 'token': 's1', 'password': 'brandnew1'});
      expect(locator<SessionService>().signedIn, isTrue);
      expect(locator<SessionService>().pendingReset, isNull);
      expect(s.nav.last, 'clear ${Routes.chatListView}');
    });
  });
}
