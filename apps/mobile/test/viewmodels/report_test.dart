import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_items.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/report/report_view.dart';
import 'package:talkbie/ui/views/report/report_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.live.emit({'type': 'msg', 'm': {'id': '6b1e9c1c968bc6553d7415aa', 'by': ben, 'text': 'Selling 4 tickets, DM me', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}}});
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  s.server.on('/chat-api/report', (_) => {'ok': true});
  s.server.on('/chat-api/chat-respond', (_) => {'ok': true});
  return s;
}

void main() {
  test('Report opens the page; why and a line go with it; then block / hide their messages here', () async {
    final x = await member();
    final conv = ConversationViewModel(roomId: 'lounge');
    final theirs = locator<ChatService>().messages('lounge').last;
    await conv.act(theirs, 'report');
    expect(x.nav.log.last, contains('report'));

    final m = ReportViewModel(roomId: 'lounge', messageId: theirs.id);
    // (nothing is picked for me: it isn't sent without a reason)
    expect(m.reason, isNull);
    final before = x.server.calls.length;
    await m.send();
    expect(x.server.calls.length, before);
    expect(m.sent, isFalse);
    m.pick(ApiReportInputReason.other);
    m.note.text = 'Asks for money in private';
    await m.send();
    expect(x.server.calls.last.$2, {'id': theirs.id, 'reason': 'other', 'note': 'Asks for money in private'});
    expect(m.sent, isTrue);
    expect(m.canBlock, isTrue);

    await m.setBlocked(true);
    expect(x.server.calls.last.$2, {'uid': ben, 'action': 'block'});
    bool shows() => conv.items.whereType<OcMessageItem>().any((i) => i.m.id == theirs.id);
    expect(shows(), isTrue);
    await m.setHidden(true);
    expect(shows(), isFalse);
    expect(locator<ChatService>().hidesAuthor('lounge', ben), isTrue);
    expect(locator<ChatService>().hidesAuthor('pm:$ben', ben), isFalse);   // (this room only)
    conv.dispose();
  });

  testWidgets('the report page and "Thanks" build in every style, light and night', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(member);
    final id = locator<ChatService>().messages('lounge').last.id;
    for (final palette in [ocDefaultPalette, ocPalettes[ocDefaultPalette]!.nightId!]) {
      for (final style in OcStyle.values) {
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
          child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: ReportView(roomId: 'lounge', messageId: id)),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'form $palette ${style.id}');
      }
    }
    await tester.tap(find.byType(OcChoiceCard).first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-send')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.byKey(const Key('report-done')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
