import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/deep_link_service.dart';
import 'package:talkbie/services/session_service.dart';

import '../helpers/oc_test_services.dart';

final link = Uri.parse('https://talkbie.test/en/chat/join-_mf7WxgUfOyQ');

void main() {
  test('which addresses are invites', () async {
    expect(DeepLinkService.inviteOf(link), '_mf7WxgUfOyQ');
    for (final x in ['https://talkbie.test/signin#a.b', 'https://talkbie.test/en/chat/g-6b1e9be452f3730f6bbe9bf2', 'https://talkbie.test/en/chat', 'https://talkbie.test/join-abcdefgh']) {
      expect(DeepLinkService.inviteOf(Uri.parse(x)), isNull, reason: x);
    }
  });

  test('in a chat only an invite of our own website opens here', () async {
    final s = await setUpServices(config: false);
    s.server.on('/chat-api/config', (_) => {...fixture('config_en.json'), 'siteUrl': 'https://talkbie.test'});
    await locator<ConfigService>().load();
    expect(DeepLinkService.ownInviteOf(link), '_mf7WxgUfOyQ');
    expect(DeepLinkService.ownInviteOf(link.replace(host: 'elsewhere.test')), isNull);
  });

  test('an invite link opens its page over the chats; one that came too early waits for them', () async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
    await locator<ConfigService>().load();
    final links = locator<DeepLinkService>();
    links.handle(link);
    expect(s.nav.log.where((x) => x.contains(Routes.joinLinkView)), isEmpty, reason: 'the app is still starting');
    links.home();
    expect(s.nav.log.where((x) => x.contains(Routes.joinLinkView)), isEmpty, reason: 'nobody signed in');
    await locator<SessionService>().restore();
    links.home();
    expect(s.nav.log.last, contains(Routes.joinLinkView));
    expect((s.nav.args.last as JoinLinkViewArguments).token, '_mf7WxgUfOyQ');
    final n = s.nav.log.length;
    links.home();
    expect(s.nav.log, hasLength(n), reason: 'once');
    links.handle(link);
    expect(s.nav.log.last, contains(Routes.joinLinkView), reason: 'the app was open');
    expect(locator<NavigationService>(), same(s.nav));
  });
}
