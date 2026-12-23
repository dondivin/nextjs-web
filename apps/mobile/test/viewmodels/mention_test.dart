import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9bf9';

Future<void> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  var n = 0;
  for (final (by, name, text) in [(ben, 'Ben Test', 'Who has the flag?'), (cleo, 'Cleo Test', 'Me!')]) {
    s.live.emit({
      'type': 'msg',
      'm': {'id': 'mm${n++}', 'by': by, 'text': text, 'ts': DateTime.now().millisecondsSinceEpoch + n, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{}},
      'profiles': {by: {'name': name, 'color': '#E0592F'}},
    });
  }
  await settled();
}

void main() {
  test('"@" offers who wrote here (newest first); letters narrow it; picking writes "@Name "', () async {
    await member();
    final m = ConversationViewModel(roomId: 'lounge');
    await m.open();
    m.text.value = const TextEditingValue(text: 'Ask @', selection: TextSelection.collapsed(offset: 5));
    expect(m.mentionPeople, [cleo, ben]);
    m.text.value = const TextEditingValue(text: 'Ask @be', selection: TextSelection.collapsed(offset: 7));
    expect(m.mentionPeople, [ben]);
    m.pickMention(ben);
    expect(m.text.text, 'Ask @Ben Test ');
    expect(m.mentionPeople, isEmpty);
    m.text.value = const TextEditingValue(text: 'mail@x', selection: TextSelection.collapsed(offset: 6));
    expect(m.mentionPeople, isEmpty, reason: 'only after a space or at the start');
    expect(ConversationViewModel(roomId: 'pm:$ben').canMention, isFalse);
    m.dispose();
  });

  testWidgets('a bubble shows "@Name" in bold', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.values.first),
      home: const Scaffold(body: OcBubble(mine: false, text: 'Ask @Ben Test about it', mentions: ['Ben Test', 'Cleo Test'])),
    ));
    final rich = tester.widget<Text>(find.byType(Text).last);
    final spans = (rich.textSpan! as TextSpan).children!.cast<TextSpan>();
    expect(spans.map((x) => x.text), ['Ask ', '@Ben Test', ' about it']);
    expect(spans[1].style!.fontWeight, FontWeight.w700);
  });
}
