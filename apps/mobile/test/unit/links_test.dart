import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/utils/links.dart';
import 'package:oddsclub/utils/message_rules.dart';

void main() {
  test('links: refused in groups, allowed in a private chat; the other rules still count around them', () {
    for (final c in (jsonDecode(File('test/fixtures/link_rules.json').readAsStringSync()) as List).cast<Map<String, Object?>>()) {
      String? rule(bool links) => OcMessageRules.check(c['text']! as String, maxLength: 400, team: false, links: links)?.$1;
      expect((rule(false), rule(true)), (c['group'], c['private']), reason: '${c['text']}');
    }
  });

  test('where the links are, without what follows them', () {
    expect(OcLinks.all('see https://a.example/x?y=1). and bbc.com, ok').map((l) => l.url), ['https://a.example/x?y=1', 'bbc.com']);
    expect(OcLinks.first('no link here, 2.5 goals'), isNull);
    expect(OcLinks.first('me@gmail.com'), isNull);
    expect('${OcLinks.uri('bbc.com/sport')}', 'https://bbc.com/sport');
    expect(OcLinks.uri('javascript://alert(1)'), isNull);
  });

  test('a preview belongs to a link of the text', () {
    expect(OcLinks.holds('look bbc.com', 'https://bbc.com/'), isTrue);
    expect(OcLinks.holds('look https://BBC.com/sport.', 'https://bbc.com/sport'), isTrue);
    expect(OcLinks.holds('look https://evil.example', 'https://bbc.com/'), isFalse);
  });
}
