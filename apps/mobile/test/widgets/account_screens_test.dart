import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/chat_unavailable/chat_unavailable_view.dart';
import 'package:talkbie/ui/views/terms/terms_view.dart';
import 'package:talkbie/ui/views/sign_in/sign_in_view.dart';
import 'package:talkbie/ui/views/sign_in_code/sign_in_code_view.dart';
import 'package:talkbie/ui/views/sign_in_password/sign_in_password_view.dart';
import 'package:talkbie/ui/views/sign_up/sign_up_view.dart';
import 'package:talkbie/ui/views/welcome/welcome_view.dart';
import 'package:talkbie/ui/widgets/common/oc_rich_text.dart';

import 'package:talkbie/ui/widgets/common/oc_button.dart';

import '../helpers/oc_test_services.dart';
import '../tool/render_store_test.dart' show loadFonts;

void main() {
  test('markup: **bold** and __em__', () {
    expect(OcRichText.parse('Every match,\n__with your people.__'), [('Every match,\n', false, false), ('with your people.', false, true)]);
    expect(OcRichText.parse('a **b** c'), [('a ', false, false), ('b', true, false), (' c', false, false)]);
  });

  testWidgets('every start and account screen builds in every style, light and night, with the server texts', (tester) async {
    late ({FakeServer server, FakeNavigation nav, FakeLive live}) s;
    await tester.runAsync(() async {
      s = await setUpServices();
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      s.server.on('/chat-api/auth-start', (_) => {'ok': true, 'id': 'c', 'token': 't', 'via': 'device', 'email': 'a***@talkbie.test', 'expiresAt': 4102444800000, 'resendIn': 30, 'device': {'name': 'Pixel 8'}});
      await locator<SessionService>().startCode('ana@talkbie.test');
    });
    final screens = <String, Widget>{
      'A2': const ChatUnavailableView(offline: false),
      'A2n': const ChatUnavailableView(offline: true),
      'A3': const WelcomeView(),
      'A4': const SignInView(),
      'A4c': const SignInCodeView(),
      'A4p': const SignInPasswordView(),
      'A5': const SignUpView(),
      'A9': const TermsView(),
    };
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        for (final e in screens.entries) {
          await tester.pumpWidget(MediaQuery(
            data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: e.value),
          ));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${e.key} $palette ${style.id}');
        }
      }
    }
    // texts come from the server: no raw keys on screen
    await tester.pumpWidget(MaterialApp(home: const SignUpView()));
    await tester.pump();
    expect(find.textContaining('auth.'), findsNothing);
    final cfg = locator<ConfigService>();
    expect(find.text(cfg.t('auth.submitSignUp')), findsOneWidget);
    // one way in: Welcome has a single "Get started" button (no separate create-account or team entry)
    await tester.pumpWidget(MaterialApp(home: const WelcomeView()));
    await tester.pump();
    expect(find.text(cfg.t('app.getStarted')), findsOneWidget);
    expect(find.text(cfg.t('auth.submitSignUp')), findsNothing);
    await tester.pumpWidget(const MaterialApp(home: SignInView()));
    await tester.pump();
    expect(find.text(cfg.t('app.signInTitle')), findsOneWidget);
    expect(find.text(cfg.t('auth.emailIntro')), findsOneWidget);
    expect(find.text(cfg.t('auth.teamSignIn')), findsNothing);
    await tester.pumpWidget(MaterialApp(home: const SignInCodeView()));
    await tester.pump();
    expect(find.textContaining('auth.'), findsNothing);
    expect(find.textContaining('Pixel 8'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('welcome on a small iPhone (SE): every word stands above the button', (tester) async {
    await tester.runAsync(() async {
      await loadFonts();
      await setUpServices();
      await locator<ConfigService>().load();
    });
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MediaQuery(data: MediaQueryData(size: Size(375, 667), disableAnimations: true), child: MaterialApp(home: WelcomeView())));
    await tester.pump();
    final t = locator<ConfigService>().t;
    expect(tester.getBottomLeft(find.text(t('app.welcomeIntro'))).dy, lessThanOrEqualTo(tester.getTopLeft(find.byType(OcButton)).dy));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sign-up on a small phone with big text: the terms and the privacy policy both fit', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(1.6), disableAnimations: true),
      child: MaterialApp(home: SignUpView()),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final link = find.text(locator<ConfigService>().t('app.privacyPolicy'));
    await tester.ensureVisible(link);
    await tester.pump();
    final box = tester.getRect(link);
    expect(box.left >= 0 && box.right <= 320, isTrue, reason: '$box');
    expect(link.hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
