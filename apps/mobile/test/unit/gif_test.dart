// GIFs of KLIPY: which addresses are believed, what is taken of its answers, and what it is told.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/models/gif.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/gif_service.dart';

import '../helpers/oc_test_services.dart';

const good = 'https://static.klipy.com/ii/a/goal.webp';
Map<String, Object?> file(String name, int w, int h, int size) => {
      'webp': {'url': 'https://static.klipy.com/ii/a/$name.webp', 'width': w, 'height': h, 'size': size},
      'gif': {'url': 'https://static.klipy.com/ii/a/$name.gif', 'width': w, 'height': h, 'size': size * 4},
    };
Map<String, Object?> item({int hd = 300000, int md = 200000, bool big = true}) => {
      'id': 1, 'slug': 'goal', 'title': ' Goal \n of the year ', 'type': 'gif', 'blur_preview': 'data:image/jpeg;base64,AAAA',
      'file': {if (big) 'hd': file('hd', 498, 280, hd), if (big) 'md': file('md', 498, 280, md), 'sm': file('sm', 220, 124, 60000), 'xs': file('xs', 90, 50, 9000)},
    };
Map<String, Object?> answer(List<Object?> list, {bool next = false}) => {'result': true, 'data': {'data': list, 'current_page': 1, 'per_page': 24, 'has_next': next}};

void main() {
  test('only KLIPY\'s own addresses, with a real size', () {
    Map<String, Object?> g([Map<String, Object?> more = const {}]) => {'url': good, 'w': 498, 'h': 280, ...more};
    expect(OcGif.parse(g({'title': ' Happy \n dance '}))!.toJson(), {'url': good, 'w': 498, 'h': 280, 'title': 'Happy dance'});
    expect(OcGif.parse(g({'url': 'https://static2.klipy.com/a.webp'})), isNotNull);
    for (final url in <Object?>[
      null, 7, '', 'http://static.klipy.com/a.webp', 'https://static.klipy.com.evil.com/a', 'https://evil.com/static.klipy.com', 'https://me@static.klipy.com/a',
      'https://static.klipy.com:8443/a', 'https://klipy.com/a', 'https://xstatic.klipy.com/a', '/api/media/x.webp', 'data:image/gif;base64,AA', 'https://static.klipy.com/${'a' * 700}',
    ]) {
      expect(OcGif.parse(g({'url': url})), isNull, reason: '$url');
    }
    for (final bad in <Map<String, Object?>>[{'w': 0}, {'h': 9000}, {'w': '3'}, {'h': double.nan}, {'w': null}]) {
      expect(OcGif.parse(g(bad)), isNull, reason: '$bad');
    }
    expect([OcGif.parse(null), OcGif.parse('x'), OcGif.parse(const {})], [null, null, null]);
  });

  test('of a result: the lighter of the big ones is sent, the small one when both are heavy; no advertisements', () {
    final g = OcGif.klipy(item())!;
    expect([g.url, g.w, g.h, g.title, g.small, g.tiny, g.preview], ['https://static.klipy.com/ii/a/md.webp', 498, 280, 'Goal of the year', 'https://static.klipy.com/ii/a/sm.webp', 'https://static.klipy.com/ii/a/xs.webp', 'data:image/jpeg;base64,AAAA']);
    expect(OcGif.klipy(item(hd: 100000))!.url, endsWith('/hd.webp'));
    expect(OcGif.klipy(item(hd: 5000000, md: 4000000))!.url, endsWith('/sm.webp'));
    expect(OcGif.klipy(item(big: false))!.url, endsWith('/sm.webp'));
    expect([OcGif.klipy({...item(), 'type': 'ad'}), OcGif.klipy({'type': 'gif', 'file': const {}}), OcGif.klipy(null), OcGif.klipy({'type': 'gif', 'file': {'sm': {'webp': {'url': 'https://evil.com/a.webp', 'width': 9, 'height': 9}}}})], [null, null, null, null]);
  });

  group('asking', () {
    late http.Response Function(http.Request) say;
    final asked = <http.Request>[];
    late GifService gifs;
    setUp(() async {
      await setUpServices();
      await locator<ConfigService>().load();
      asked.clear();
      gifs = GifService(client: () => MockClient((r) async {
            asked.add(r);
            return say(r);
          }));
    });
    http.Response json(Object? j) => http.Response.bytes(utf8.encode(jsonEncode(j)), 200);

    test('the words, the page and the language go to KLIPY; nothing about me', () async {
      say = (_) => json(answer([item(), {'type': 'ad'}], next: true));
      final r = await gifs.search('but & célébration', page: 3);
      expect([r.gifs.single.title, r.more], ['Goal of the year', true]);
      final u = asked.single.url;
      expect([u.scheme, u.host, u.path], ['https', 'api.klipy.com', '/api/v1/test-key-123/gifs/search']);
      expect(u.queryParameters, {'q': 'but & célébration', 'page': '3', 'per_page': '24', 'locale': 'en_US', 'content_filter': 'high', 'format_filter': 'webp,gif'});
      expect(asked.single.headers.keys.toSet(), {'accept'}, reason: 'no account, no token, no device');
      await gifs.trending();
      expect([asked.last.url.path, asked.last.url.queryParameters.containsKey('q')], ['/api/v1/test-key-123/gifs/trending', false]);
    });

    test('too many, broken, unreadable, offline: said in words, without the key', () async {
      final t = locator<ConfigService>().t;
      Future<void> says(http.Response Function(http.Request) answer, String words) async {
        say = answer;
        await expectLater(gifs.trending(), throwsA(isA<OcError>().having((e) => e.message, 'message', words).having((e) => '$e', 'text', isNot(contains('test-key')))));
      }

      await says((_) => http.Response('', 429), t('gif.err.busy'));
      await says((_) => http.Response('', 500), t('gif.err.load'));
      await says((_) => http.Response('<html>', 200), t('gif.err.load'));
      await says((_) => json({'result': false}), t('gif.err.load'));
      await says((r) => throw http.ClientException('offline', r.url), t('gif.err.load'));
    });
  });

  test('without a key on the server there are no GIFs', () async {
    final s = await setUpServices();
    s.server.on('/chat-api/config', (_) => {...fixture('config_en.json'), 'gifs': null});
    await locator<ConfigService>().load();
    expect(locator<GifService>().on, isFalse);
  });
}
