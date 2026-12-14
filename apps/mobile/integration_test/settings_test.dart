// End to end: account and settings against a dev API with fresh test accounts (`pnpm seed:test` first):
//   flutter test integration_test/settings_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/theme_service.dart';
import 'package:oddsclub/ui/common/theme/oc_chat_look.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/account/account_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('account: profile, privacy, notifications, appearance, language', (tester) async {
    OcType.useGoogleFonts = false;
    await app.main();
    await until(tester, find.byWidgetPredicate((w) => w is Text && (w.data == t('app.haveAccount') || w.data == t('app.dock.chats'))));
    await settle(tester);
    if (!locator<SessionService>().signedIn) {
      await tapText(tester, t('app.haveAccount'));
      await until(tester, find.text(t('app.signInTitle')));
      await type(tester, 0, 'ana@oddsclub.test');
      await type(tester, 1, 'oddsclub-test-1');
      await tapText(tester, t('auth.submitSignIn'));
    }
    await until(tester, find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ben Test'));
    await noToast(tester);
    final chat = locator<ChatService>(), theme = locator<ThemeService>();
    final before = (palette: theme.palette.id, style: theme.style, look: theme.look);

    // F1
    await tester.tap(find.bySemanticsLabel(t('auth.accountAria')));
    await until(tester, find.byType(AccountView));
    await shot(tester, 'F1-account');

    // F2: rename (then back)
    await tapText(tester, 'Ana Test');
    await until(tester, find.text(t('auth.profileTitle')));
    await tester.enterText(find.byType(TextField).last, 'Ana Tester');
    await tester.pump();
    await shot(tester, 'F2-edit-profile');
    await tapText(tester, t('auth.saveProfile'));
    await until(tester, find.text('Ana Tester'));
    expect(chat.profiles[chat.uid]!.name, 'Ana Tester');
    await noToast(tester);

    // F3
    await tapText(tester, t('app.whoCanMessage'));
    await until(tester, find.text(t('app.pm.anyoneHint')));
    await tapText(tester, t('pm.policy.everyone'));
    await until(tester, find.text(t('pm.policy.saved')));
    expect(chat.pmPolicy, ApiMePmPolicy.everyone);
    await shot(tester, 'F3-who-can-message');
    await tapText(tester, t('pm.policy.request'));
    await settle(tester, const Duration(seconds: 1));
    await noToast(tester);
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await until(tester, find.byType(AccountView));
    await tester.pumpAndSettle();

    // F4
    await tapText(tester, t('app.notifications'));
    await until(tester, find.text(t('app.lockText')));
    await tester.tap(find.byType(OcSwitch).first);
    await settle(tester, const Duration(seconds: 1));
    expect(chat.lockText, isFalse);
    await shot(tester, 'F4-notifications');
    await tester.tap(find.byType(OcSwitch).first);
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await until(tester, find.byType(AccountView));
    await tester.pumpAndSettle();

    // F5–F8
    await tapText(tester, t('app.theme'));
    await until(tester, find.text(t('app.themeIntro')));
    final meadow = theme.pickable.where((p) => !p.dark).toList()[1];
    await tester.tap(find.bySemanticsLabel(meadow.label).first);
    await tapText(tester, OcStyle.glass.label);
    await settle(tester, const Duration(seconds: 1));
    expect(theme.palette.id, meadow.id);
    await shot(tester, 'F5-theme');
    await tapText(tester, t('app.nextBubbles'));
    await until(tester, find.text(t('app.textSize')));
    await tester.tap(find.bySemanticsLabel(t('app.bubble.pill')));
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'F6-bubbles');
    await tapText(tester, t('app.nextWallpaper'));
    await until(tester, find.text(t('app.dimAtNight')));
    await tester.tap(find.bySemanticsLabel(t('app.wall.dots')));
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'F7-wallpaper');
    await tapText(tester, t('app.nextFont'));
    await until(tester, find.text(t('app.font.readableHint')));
    await tapText(tester, t('app.font.readable'));
    await settle(tester, const Duration(seconds: 1));
    await shot(tester, 'F8-font');
    expect(theme.look.bubble, OcBubbleShape.pill);
    expect(theme.look.wallpaper, OcWallpaper.dots);
    await tapText(tester, t('pm.done'));
    await until(tester, find.byType(AccountView));
    await tester.pumpAndSettle();

    // F9: French, then back to English
    await tapText(tester, t('app.language'));
    await until(tester, find.text(t('app.searchLanguages')));
    await tapText(tester, 'Français');
    await until(tester, find.text('Langue'));
    expect(locator<ConfigService>().locale, 'fr');
    await shot(tester, 'F9-language-fr');
    await tapText(tester, 'English');
    await until(tester, find.text('Language'));

    // the new look in a conversation
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await until(tester, find.byType(AccountView));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(t('app.back')).last);
    await until(tester, find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ben Test'));
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is OcChatRow && w.title == 'Ben Test'));
    await until(tester, find.byType(OcComposer));
    await settle(tester, const Duration(seconds: 2));
    await shot(tester, 'C1-new-look');

    // put things back
    await chat.saveProfile(name: 'Ana Test');
    await theme.setPalette(before.palette);
    await theme.setStyle(before.style);
    await theme.setLook(before.look);
  });
}
