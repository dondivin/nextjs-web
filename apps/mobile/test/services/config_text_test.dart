// What is put into a text (a name, an address) is shown as it is: `**` and `__` are bold and colour only in the text itself.
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/widgets/common/oc_rich_text.dart';

import '../helpers/oc_test_services.dart';

void main() {
  test('stars and underscores of a name or an address stay', () async {
    await setUpServices();
    final c = locator<ConfigService>();
    await c.load();
    expect(c.t('auth.codeIntroEmail', {'email': 'di****@talkbie.test'}), contains('di****@talkbie.test'));
    expect(c.t('app.reportAnon', {'name': '__bob__ {n}'}), contains('__bob__ {n}'));
    expect(c.t('auth.codeIntroEmail', {'email': 'x'}), isNot(contains('**')));
    // drawn with its markup: the name still isn't bold
    final pieces = OcRichText.parse(c.raw('app.devices.pickText', {'device': 'My**phone**'}));
    expect(pieces.map((x) => x.$1).join().replaceAll('\u2060', ''), contains('My**phone**'));
  });

  test('the whole address I typed is shown, not the server\'s hidden one', () async {
    final s = await setUpServices();
    s.server.on('/chat-api/auth-start', (_) => {'ok': true, 'id': 'f1', 'token': 't', 'via': 'email', 'email': 'di****@talkbie.test', 'expiresAt': DateTime.now().millisecondsSinceEpoch + 600000, 'resendIn': 60});
    final f = await locator<SessionService>().startCode(' Dina0214@talkbie.test ');
    expect(f.email, 'dina0214@talkbie.test');
  });
}
