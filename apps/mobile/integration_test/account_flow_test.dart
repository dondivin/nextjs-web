// End to end against a dev API with the test accounts (`pnpm seed:test`):
//   flutter test integration_test -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
// The API must keep test emails (MAIL_TEST=on) so the test can read the sign-in codes.
// Never against production: it creates an account (dan…@oddsclub.test).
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
    await until(tester, find.text(t('app.getStarted')));
  }

  testWidgets('start and account screens against the dev API', (tester) async {
    OcType.useGoogleFonts = false;   // no font downloads during the test (bundle the .ttf files for the app)
    await app.main();
    // A3 Welcome (or home when a sign-in is kept from a previous run)
    await until(tester, find.byWidgetPredicate((w) => w is Text && (w.data == t('app.dock.chats') || w.data == t('app.getStarted'))));
    await settle(tester);
    if (locator<SessionService>().signedIn) await signOut(tester);
    await shot(tester, 'A3-welcome');

    // A4 → A4c → signed in (code by email)
    await tapText(tester, t('app.getStarted'));
    await until(tester, find.text(t('app.signInTitle')));
    await shot(tester, 'A4-sign-in');
    await type(tester, 0, 'ana@x');
    await tapText(tester, t('auth.sendCode'));
    await until(tester, find.text(t('auth.err.email')));
    await shot(tester, 'A4e-email-checked');
    var asked = DateTime.now();
    await type(tester, 0, 'ana@oddsclub.test');
    await tapText(tester, t('auth.sendCode'));
    await until(tester, find.text(t('auth.codeTitle')));
    await shot(tester, 'A4c-code');
    await type(tester, 0, '000000');
    await settle(tester);
    expect(locator<SessionService>().signedIn, isFalse);
    await shot(tester, 'A4c-wrong-code');
    await type(tester, 0, await codeSentTo('ana@oddsclub.test', after: asked));   // (6 digits: sent by itself)
    await until(tester, find.text(t('app.dock.chats')));
    expect(locator<SessionService>().name, 'Ana Test');
    await shot(tester, 'home-signed-in');
    await signOut(tester);

    // a new email → A4c → A5 name → A9 → account created
    final n = DateTime.now().millisecondsSinceEpoch % 100000;
    await tapText(tester, t('app.getStarted'));
    await until(tester, find.text(t('app.signInTitle')));
    asked = DateTime.now();
    await type(tester, 0, 'dan$n@oddsclub.test');
    await tapText(tester, t('auth.sendCode'));
    await until(tester, find.text(t('auth.codeTitle')));
    await type(tester, 0, await codeSentTo('dan$n@oddsclub.test', after: asked));
    await until(tester, find.text(t('auth.newAccountTitle')));
    await shot(tester, 'A5-new-account');
    await type(tester, 0, 'Ana Test');   // taken
    await tapText(tester, t('terms.agree'));
    await tapText(tester, t('auth.submitSignUp'));
    await until(tester, find.text(t('auth.err.nameTaken')));
    await shot(tester, 'A5e-name-taken-from-server');
    await tapText(tester, ConfigService.plain(locator<ConfigService>().raw('terms.title')));
    await until(tester, find.text(t('terms.gotIt')));
    await shot(tester, 'A9-house-rules');
    await tapText(tester, t('terms.gotIt'));
    await until(tester, find.text(t('auth.newAccountTitle')));
    await type(tester, 0, 'Dan $n');
    await tapText(tester, t('auth.submitSignUp'));
    await until(tester, find.text(t('app.dock.chats')));
    expect(locator<SessionService>().name, 'Dan $n');
    await shot(tester, 'home-new-account-toast');
    await signOut(tester);
  });
}
