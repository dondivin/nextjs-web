// End to end against a dev API with the test accounts (`pnpm seed:test`):
//   flutter test integration_test -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
// Never against production: it creates an account (dan…@oddsclub.test) and a reset request for ana@oddsclub.test.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';

import 'package:oddsclub/ui/views/account/account_view.dart';

import 'helpers.dart';

void main() {
  // let the app's own pointer cancels through (a menu opening under a held finger cancels it, as on a phone)
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  /// home is the chat list: sign out from the account sheet
  Future<void> signOut(WidgetTester tester) async {
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
    await until(tester, find.byType(AccountView));
    await tapText(tester, t('auth.signOut'));   // (scrolls: it is below the settings)
    await until(tester, find.text(t('app.haveAccount')));
  }

  testWidgets('start and account screens against the dev API', (tester) async {
    OcType.useGoogleFonts = false;   // no font downloads during the test (bundle the .ttf files for the app)
    await app.main();
    // A3 Welcome (or home when a sign-in is kept from a previous run)
    await until(tester, find.byWidgetPredicate((w) => w is Text && (w.data == t('app.dock.chats') || w.data == t('app.haveAccount'))));
    await settle(tester);
    if (locator<SessionService>().signedIn) await signOut(tester);
    await shot(tester, 'A3-welcome');

    // A4 → A4e → signed in
    await tapText(tester, t('app.haveAccount'));
    await until(tester, find.text(t('app.signInTitle')));
    await shot(tester, 'A4-sign-in');
    await type(tester, 0, 'ana@oddsclub.test');
    await type(tester, 1, 'not-her-password');
    await tapText(tester, t('auth.submitSignIn'));
    await until(tester, find.text(t('auth.err.invalid')));
    await shot(tester, 'A4e-wrong-password');
    await type(tester, 1, 'oddsclub-test-1');
    await tapText(tester, t('auth.submitSignIn'));
    await until(tester, find.text(t('app.dock.chats')));
    expect(locator<SessionService>().name, 'Ana Test');
    await shot(tester, 'home-signed-in');
    await signOut(tester);

    // A5 → A5e → A9 → account created
    await tapText(tester, t('auth.submitSignUp'));
    await until(tester, find.text(t('auth.signUpTitle')));
    await shot(tester, 'A5-create-account');
    await type(tester, 0, 'Ana Test');   // taken
    await type(tester, 1, 'dan@x');
    await type(tester, 2, 'short');
    await tapText(tester, t('auth.submitSignUp'));
    await until(tester, find.text(t('auth.err.email')));
    await shot(tester, 'A5e-checked-on-phone');
    final n = DateTime.now().millisecondsSinceEpoch % 100000;
    await type(tester, 1, 'dan$n@oddsclub.test');
    await type(tester, 2, 'oddsclub-test-1');
    await tapText(tester, t('rules.agree'));
    await tapText(tester, t('auth.submitSignUp'));
    await until(tester, find.text(t('auth.err.nameTaken')));
    await shot(tester, 'A5e-name-taken-from-server');
    await tapText(tester, ConfigService.plain(locator<ConfigService>().raw('rules.title')));
    await until(tester, find.text(t('rules.gotIt')));
    await shot(tester, 'A9-house-rules');
    await tapText(tester, t('rules.gotIt'));
    await until(tester, find.text(t('auth.signUpTitle')));
    await type(tester, 0, 'Dan $n');
    await tapText(tester, t('auth.submitSignUp'));
    await until(tester, find.text(t('app.dock.chats')));
    expect(locator<SessionService>().name, 'Dan $n');
    await shot(tester, 'home-new-account-toast');
    await signOut(tester);

    // A6 → A7 waiting → cancel
    await tapText(tester, t('app.haveAccount'));
    await until(tester, find.text(t('app.signInTitle')));
    await type(tester, 0, 'ana@oddsclub.test');
    await tapText(tester, t('auth.forgot'));
    await until(tester, find.text(t('auth.forgotTitle')));
    await type(tester, 1, 'Testing the app reset flow');
    await shot(tester, 'A6-forgot');
    await tapText(tester, t('auth.submitForgot'));
    await until(tester, find.text(t('auth.reset.waitTitle')));
    expect(locator<SessionService>().pendingReset?.email, 'ana@oddsclub.test');
    await shot(tester, 'A7-waiting');
    await tapText(tester, t('auth.reset.cancel'));
    await until(tester, find.text(t('auth.forgotTitle')));
    expect(locator<SessionService>().pendingReset, isNull);
    await shot(tester, 'A6-after-cancel');
  });
}
