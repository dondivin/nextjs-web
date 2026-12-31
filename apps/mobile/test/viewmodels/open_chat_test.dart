// "Message" and "Search" on the page of a person or a group (31 December 2026): opened from their chat, they go back to it. It
// used to put the same chat a second time on top of itself.
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/ui/common/oc_open_chat.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/live_service.dart';

import '../helpers/oc_test_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('another page: the chat takes its place; from the chat itself: back to it, with its search bar when asked', () async {
    final s = await setUpServices();
    s.server.on('/chat-api/presence', (_) => {'ok': true});
    s.server.on('/chat-api/typing', (_) => {'ok': true});
    await OcOpenChat.go('g:1');
    expect(s.nav.last, 'replace ${Routes.conversationView}');
    expect((s.nav.args.last as ConversationViewArguments).searchFor, isNull);
    await OcOpenChat.go('g:1', searching: true);
    expect((s.nav.args.last as ConversationViewArguments).searchFor, '');

    await locator<LiveService>().setRoom('g:1');
    final asked = <String?>[];
    void hear() => asked.add(OcOpenChat.search.value);
    OcOpenChat.search.addListener(hear);
    await OcOpenChat.go('g:1');
    expect(s.nav.last, 'popUntil');
    expect(asked, isEmpty);
    await OcOpenChat.go('g:1', searching: true);
    expect(s.nav.last, 'popUntil');
    expect(asked.last, 'g:1');
    await OcOpenChat.go('g:2');
    expect(s.nav.last, 'replace ${Routes.conversationView}', reason: 'the page of someone else, opened from this chat');
    OcOpenChat.search.removeListener(hear);
  });
}
