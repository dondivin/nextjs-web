import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/models/oc_renew.dart';
import 'package:oddsclub/services/api/http_transport.dart';
import 'package:oddsclub/services/device_key_service.dart';
import 'package:oddsclub/services/device_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/storage_service.dart';

import '../helpers/oc_test_services.dart';

int _in(Duration d) => DateTime.now().add(d).millisecondsSinceEpoch ~/ 1000;

Map<String, Object?> _newToken(String token) => {'token': token, 'exp': _in(const Duration(days: 3)), 'name': 'Ana'};

void main() {
  group('a new token with the key of the phone (no code)', () {
    test('the token has run out: the phone proves itself and keeps the new token', () async {
      final s = await setUpServices(
        secrets: {OcStorageKeys.token: 'old', OcStorageKeys.tokenExp: '${_in(const Duration(hours: -2))}', OcStorageKeys.name: 'Ana'},
      );
      s.server.on('/chat-api/session-renew', (_) => _newToken('fresh'));
      final session = locator<SessionService>();
      await session.restore();
      expect(session.signedIn, isTrue);
      expect(session.token, 'fresh');
      expect(session.expiresAt!.isAfter(DateTime.now().add(const Duration(days: 2))), isTrue);
      // what the server received: this device, the time, and a signature of both that the public key verifies
      final body = s.server.calls.single.$2;
      final id = await locator<DeviceService>().id();
      expect(body['device'], id);
      final pub = await locator<DeviceKeyService>().publicKey();
      expect(DeviceKeyService.verify(pub, 'oc-renew:v1:$id:${body['at']}', body['sig']! as String), isTrue);
      expect(await locator<StorageService>().readSecret(OcStorageKeys.token), 'fresh');
    });

    test('the server says this phone is no longer the account\'s device: signed out', () async {
      final s = await setUpServices(
        secrets: {OcStorageKeys.token: 'old', OcStorageKeys.tokenExp: '${_in(const Duration(days: -5))}', OcStorageKeys.name: 'Ana'},
      );
      s.server.fail('/chat-api/session-renew', 401, 'This phone is no longer signed in.');
      final session = locator<SessionService>();
      await session.restore();
      expect(session.signedIn, isFalse);
      expect(await locator<StorageService>().readSecret(OcStorageKeys.token), isNull);
    });

    test('no network, a busy server or a wrong clock: stays signed in, nothing is ended', () async {
      for (final status in [0, 429, 409, 500]) {
        final s = await setUpServices(
          secrets: {OcStorageKeys.token: 'old', OcStorageKeys.tokenExp: '${_in(const Duration(days: -40))}', OcStorageKeys.name: 'Ana'},
        );
        s.server.fail('/chat-api/session-renew', status, 'x');
        final session = locator<SessionService>();
        await session.restore();
        expect(session.signedIn, isTrue, reason: 'status $status');
        expect(session.token, 'old');
        // …and the next try works
        s.server.on('/chat-api/session-renew', (_) => _newToken('later'));
        expect(await session.renew(), OcRenew.renewed);
        expect(session.token, 'later');
      }
    });

    test('a sign-in from before keys cannot be renewed: it ends when the token ran out, and gets its key while it lasts', () async {
      final s = await setUpServices(
        secrets: {
          OcStorageKeys.token: 'old',
          OcStorageKeys.tokenExp: '${_in(const Duration(days: -1))}',
          OcStorageKeys.name: 'Ana',
          OcStorageKeys.deviceKey: 'b' * 64,
        },
      );
      // (a key on the phone, but the server never got it)
      await locator<SessionService>().restore();
      expect(locator<SessionService>().signedIn, isFalse);
      expect(s.server.paths, isNot(contains('/chat-api/session-renew')));

      final t = await setUpServices(
        secrets: {
          OcStorageKeys.token: 'tok',
          OcStorageKeys.tokenExp: '${_in(const Duration(days: 2))}',
          OcStorageKeys.name: 'Ana',
          OcStorageKeys.deviceKey: 'b' * 64,
          OcStorageKeys.deviceKeyOnServer: '',
        },
      );
      t.server.on('/chat-api/device-key-set', (_) => {});
      await locator<SessionService>().restore();
      await pumpEventQueue();
      final pub = await locator<DeviceKeyService>().publicKey();
      expect(t.server.calls.where((c) => c.$1 == '/chat-api/device-key-set').single.$2, {'key': pub});
      expect(await locator<StorageService>().readSecret(OcStorageKeys.deviceKeyOnServer), '1');
    });

    test('calls that fail together wait for one renewal', () async {
      final s = await setUpServices(
        secrets: {OcStorageKeys.token: 'old', OcStorageKeys.tokenExp: '${_in(const Duration(hours: 2))}', OcStorageKeys.name: 'Ana'},
      );
      s.server.on('/chat-api/session-renew', (_) => _newToken('fresh'));
      final session = locator<SessionService>();
      final all = await Future.wait([session.renew(), session.renew(), session.renew()]);
      expect(all, everyElement(OcRenew.renewed));
      expect(s.server.paths.where((p) => p == '/chat-api/session-renew'), hasLength(1));
    });

    test('before a long call: renewed when it ends within a day, left alone otherwise', () async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 'a', OcStorageKeys.tokenExp: '${_in(const Duration(days: 2))}', OcStorageKeys.name: 'Ana'});
      final session = locator<SessionService>();
      await session.restore();
      s.server.on('/chat-api/session-renew', (_) => {'token': 'short', 'exp': _in(const Duration(hours: 5)), 'name': 'Ana'});
      await session.ensureFresh(); // two days left: nothing to do
      expect(s.server.paths, isEmpty);
      expect(await session.renew(), OcRenew.renewed); // (a token with 5 hours left)
      expect(session.token, 'short');
      s.server.on('/chat-api/session-renew', (_) => _newToken('fresh'));
      await session.ensureFresh();
      expect(session.token, 'fresh');
      await session.ensureFresh(); // three days left again: no second call
      expect(s.server.paths.where((p) => p == '/chat-api/session-renew'), hasLength(2));
    });
  });

  group('the network layer', () {
    OcHttpTransport make(MockClient client, {required String? Function() token, Future<OcRenew> Function()? onUnauthorized, void Function()? onSignedOut}) =>
        OcHttpTransport(baseUrl: 'http://x', token: token, locale: () => 'en', client: client, onSignedOut: onSignedOut, onUnauthorized: onUnauthorized);

    http.Response ok() => http.Response('{"ok":true}', 200);
    http.Response no() => http.Response('{"error":"no"}', 401);

    test('a 401 renews the token and makes the call again, once', () async {
      var token = 'old';
      final seen = <String?>[];
      final t = make(
        MockClient((r) async {
          seen.add(r.headers['authorization']);
          return r.headers['authorization'] == 'JWT new' ? ok() : no();
        }),
        token: () => token,
        onUnauthorized: () async {
          token = 'new';
          return OcRenew.renewed;
        },
      );
      expect(await t.postJson('/chat-api/send', {}), {'ok': true});
      expect(seen, ['JWT old', 'JWT new']);
    });

    test('a 401 after the renewal ends the sign-in (no loop); revoked ends it at once; unknown only fails the call', () async {
      var ended = 0;
      var asked = 0;
      final again = make(
        MockClient((_) async => no()),
        token: () => 't',
        onUnauthorized: () async {
          asked++;
          return OcRenew.renewed;
        },
        onSignedOut: () => ended++,
      );
      await expectLater(again.postJson('/chat-api/send', {}), throwsA(isA<OcError>()));
      expect(asked, 1);
      expect(ended, 1);

      final revoked = make(MockClient((_) async => no()), token: () => 't', onUnauthorized: () async => OcRenew.revoked, onSignedOut: () => ended++);
      await expectLater(revoked.postJson('/chat-api/send', {}), throwsA(isA<OcError>()));
      expect(ended, 2);

      final unknown = make(MockClient((_) async => no()), token: () => 't', onUnauthorized: () async => OcRenew.unknown, onSignedOut: () => ended++);
      await expectLater(unknown.postJson('/chat-api/send', {}), throwsA(isA<OcError>().having((e) => e.status, 'status', 401)));
      expect(ended, 2);
    });

    test('the renew call sends no token and never starts a renewal of its own', () async {
      var asked = 0;
      String? sent = 'unset';
      final t = make(
        MockClient((r) async {
          sent = r.headers['authorization'];
          return no();
        }),
        token: () => 'expired',
        onUnauthorized: () async {
          asked++;
          return OcRenew.renewed;
        },
        onSignedOut: () => asked += 100,
      );
      await expectLater(t.postJson('/chat-api/session-renew', {}), throwsA(isA<OcError>()));
      expect(sent, isNull);
      expect(asked, 0);
    });
  });
}
