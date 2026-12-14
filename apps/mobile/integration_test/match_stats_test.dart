// End to end: C12 Match stats against a dev API. Needs a match on the board with details (the dev server has no
// football key, so the details are put on a test match by hand: home "Harbour City", away "Northgate").
//   flutter test integration_test/match_stats_test.dart -d <simulator> --dart-define=OC_API_BASE=http://localhost:3001
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/main.dart' as app;
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/views/conversation/conversation_view.dart';
import 'package:oddsclub/ui/views/match_stats/match_stats_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().shouldPropagateDevicePointerEvents = true;

  testWidgets('match stats: from the room header; stats, line-ups, timeline, odds', (tester) async {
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
    await until(tester, find.text(t('chat.lounge')));
    await noToast(tester);

    // the Matches tab, the match room, then its header → C12
    await tester.tap(find.text(t('app.dock.matches')).last);
    await settle(tester, const Duration(seconds: 1));
    final room = find.byWidgetPredicate((w) => w is OcMatchCard && w.home == 'Harbour City');
    await until(tester, room);
    await tester.tap(room.first);
    await until(tester, find.byType(ConversationView));
    await until(tester, find.byType(OcMatchHeader));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.byType(OcMatchHeader));
    await until(tester, find.byType(MatchStatsView));

    // C12 statistics (first tab)
    await until(tester, find.text(t('st.possession')));
    expect(find.text('58%'), findsOneWidget);
    expect(find.text('${t('md.ht')} 1–1'), findsOneWidget);
    expect(find.text(t('md.chat')), findsNothing);   // (came from the room)
    await shot(tester, 'C12-stats');

    // C12l line-ups
    await tester.tap(find.text(t('md.lineups')));
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('Okafor (C)'), findsOneWidget);
    await shot(tester, 'C12l-lineups');

    // C12t timeline
    await tester.tap(find.text(t('md.timeline')));
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text(t('app.subInOut', {'in': 'Jay Kerr', 'out': 'Max Brandt'})), findsOneWidget);
    expect(find.text(t('match.halfTime')), findsOneWidget);
    await shot(tester, 'C12t-timeline');

    // C12o odds before kick-off (live: no outcome yet)
    await tester.tap(find.text(t('app.odds')));
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('1.85'), findsOneWidget);
    expect(find.text('3.40'), findsOneWidget);
    await shot(tester, 'C12o-odds');

    // back to the room
    await tester.tap(find.bySemanticsLabel(t('app.back')).first);
    await until(tester, find.byType(OcMatchHeader));
    await gone(tester, find.byType(MatchStatsView));
  });
}
