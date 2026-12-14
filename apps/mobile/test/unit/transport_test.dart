import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/api/generated/api_client.g.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/api/http_transport.dart';

void main() {
  late http.Request last;
  String? token;
  var signedOut = 0;

  OcHttpTransport transport(http.Response Function(http.Request) answer) => OcHttpTransport(
        baseUrl: 'http://api.test',
        token: () => token,
        locale: () => 'fr',
        onSignedOut: () => signedOut++,
        client: MockClient((r) async {
          last = r;
          return answer(r);
        }),
      );
  OcApi api(http.Response Function(http.Request) answer) => OcApi(transport(answer));

  setUp(() {
    token = null;
    signedOut = 0;
  });

  test('sends the headers and reads the answer', () async {
    final r = await api((_) => http.Response(jsonEncode({'name': 'Ana Test', 'token': 't0k', 'exp': 1800000000}), 200))
        .login(const ApiLoginInput(email: 'ana@oddsclub.test', password: 'oddsclub-test-1'));
    expect(r.name, 'Ana Test');
    expect(r.token, 't0k');
    expect(last.url.toString(), 'http://api.test/chat-api/login');
    expect(last.headers['x-oc-locale'], 'fr');
    expect(last.headers['x-oc-client'], 'app');
    expect(last.headers.containsKey('authorization'), isFalse);
    expect(jsonDecode(last.body), {'email': 'ana@oddsclub.test', 'password': 'oddsclub-test-1'});
  });

  test('adds the token when signed in', () async {
    token = 'abc';
    await transport((_) => http.Response(jsonEncode({'ok': true, 'items': []}), 200)).get('/x', {});
    expect(last.headers['authorization'], 'JWT abc');
  });

  test('an { error } answer becomes an OcError with the server text', () async {
    final body = File('test/fixtures/error_login.json').readAsStringSync();
    await expectLater(
      api((_) => http.Response(body, 400)).login(const ApiLoginInput(email: 'a@b.cd', password: 'wrongwrong')),
      throwsA(isA<OcError>().having((e) => e.status, 'status', 400).having((e) => e.message, 'message', 'Email or password is incorrect.')),
    );
  });

  test('401 with a token ends the session; without a token it does not', () async {
    final a = transport((_) => http.Response('{"error":"Sign in first."}', 401));
    await expectLater(a.get('/x', {}), throwsA(isA<OcError>().having((e) => e.signIn, 'signIn', isTrue)));
    expect(signedOut, 0);
    token = 'old';
    await expectLater(a.get('/x', {}), throwsA(isA<OcError>()));
    expect(signedOut, 1);
  });

  test('no network → offline error', () async {
    final a = OcHttpTransport(baseUrl: 'http://api.test', token: () => null, locale: () => 'en', client: MockClient((_) => throw http.ClientException('down')));
    await expectLater(a.get('/x', {}), throwsA(isA<OcError>().having((e) => e.offline, 'offline', isTrue)));
  });

  test('a 200 that is not JSON is an error, not a crash', () async {
    await expectLater(transport((_) => http.Response('<html>', 200)).get('/x', {}), throwsA(isA<OcError>().having((e) => e.status, 'status', 500)));
  });
}
