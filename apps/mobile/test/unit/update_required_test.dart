import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/services/start_service.dart';
import 'package:oddsclub/utils/version.dart';

import '../helpers/oc_test_services.dart';

void main() {
  test('versions compare part by part', () {
    expect(compareVersions('1.9.0', '1.10.0'), lessThan(0));
    expect(compareVersions('1.2', '1.2.0'), 0);
    expect(compareVersions('2.0.0+31', '1.9.9'), greaterThan(0));
  });

  test('J12 an app older than the server allows goes to Update first', () async {
    final s = await setUpServices(config: false);
    final cfg = fixture('config_en.json');
    s.server.on('/chat-api/config', (_) => {...cfg, 'app': {'minVersion': '1.2.0', 'ios': 'https://apps.apple.com/app/id1', 'android': null}});
    StartService.appVersion = () async => '1.1.0';
    addTearDown(() => StartService.appVersion = () async => '1.0.0');
    await locator<StartService>().start();
    expect(s.nav.log.last, contains('update-required'));

    s.nav.log.clear();
    StartService.appVersion = () async => '1.2.0';
    await locator<StartService>().start();
    expect(s.nav.log.last, isNot(contains('update-required')));
  });
}
