import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/pending_reset.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/chat_unavailable/chat_unavailable_view.dart';
import 'package:oddsclub/ui/views/forgot_password/forgot_password_view.dart';
import 'package:oddsclub/ui/views/house_rules/house_rules_view.dart';
import 'package:oddsclub/ui/views/new_password/new_password_view.dart';
import 'package:oddsclub/ui/views/reset_status/reset_status_view.dart';
import 'package:oddsclub/ui/views/sign_in/sign_in_view.dart';
import 'package:oddsclub/ui/views/sign_up/sign_up_view.dart';
import 'package:oddsclub/ui/views/welcome/welcome_view.dart';
import 'package:oddsclub/ui/widgets/common/oc_rich_text.dart';

import '../helpers/oc_test_services.dart';

void main() {
  test('markup: **bold** and __em__', () {
    expect(OcRichText.parse('Every match,\n__with your people.__'), [('Every match,\n', false, false), ('with your people.', false, true)]);
    expect(OcRichText.parse('a **b** c'), [('a ', false, false), ('b', true, false), (' c', false, false)]);
  });

  test('a kept reset that cannot be read counts as none', () {
    expect(PendingReset.decode('{bad'), isNull);
    final p = PendingReset(id: 'i', secret: 's', email: 'e@x.io', at: DateTime(2026, 1, 2, 3, 4));
    expect(PendingReset.decode(p.encode())!.at, p.at);
  });

  testWidgets('every start and account screen builds in every style, light and night, with the server texts', (tester) async {
    late ({FakeServer server, FakeNavigation nav, FakeLive live}) s;
    await tester.runAsync(() async {
      s = await setUpServices(secrets: {OcStorageKeys.reset: PendingReset(id: 'r', secret: 's', email: 'ana@oddsclub.test', at: DateTime(2026, 12, 13, 20, 14)).encode()});
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
    });
    s.server.on('/chat-api/reset-status', (_) => {'ok': true, 'status': 'pending', 'email': 'ana@oddsclub.test'});
    final screens = <String, Widget>{
      'A2': const ChatUnavailableView(offline: false),
      'A2n': const ChatUnavailableView(offline: true),
      'A3': const WelcomeView(),
      'A4': const SignInView(),
      'A5': const SignUpView(),
      'A6': const ForgotPasswordView(email: 'ana@oddsclub.test'),
      'A7': const ResetStatusView(),
      'A8': const NewPasswordView(),
      'A9': const HouseRulesView(accept: true),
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
    expect(find.text(locator<ConfigService>().t('auth.submitSignUp')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
