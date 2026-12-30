// The texts of both stores: inside the stores' limits, in both languages, and with what they must say.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String block(String text, String lang) => RegExp('<$lang>\n(.*?)\n</$lang>', dotAll: true).firstMatch(text)![1]!;
String field(String text, String name) => RegExp('^\\[$name\\]\n(.*?)(?=\n\\[\\w+\\]\n|\$(?![\\s\\S]))', dotAll: true, multiLine: true).firstMatch(text)![1]!;

void main() {
  String play(String f) => File('store/play/$f.txt').readAsStringSync();
  final apple = File('store/apple/app_store.txt').readAsStringSync();
  for (final lang in ['en-US', 'fr-FR']) {
    test('$lang: lengths', () {
      for (final (text, most) in [
        (block(play('short_description'), lang), 80),
        (block(play('full_description'), lang), 4000),
        (block(play('whats_new'), lang), 500),
        for (final (f, n) in [('name', 30), ('subtitle', 30), ('promo', 170), ('keywords', 100), ('description', 4000), ('whats_new', 4000)]) (field(block(apple, lang), f), n),
      ]) {
        expect(text.trim(), isNotEmpty);
        expect(text.runes.length, lessThanOrEqualTo(most), reason: text.split('\n').first);
      }
    });

    test('$lang: Google Translate is named with a link (Google’s rule), and nothing is about betting', () {
      final full = block(play('full_description'), lang);
      expect(full, contains('https://cloud.google.com/translate'));
      expect(full, isNot(contains(RegExp(r'\b(bet|bets|betting|odds|paris?|cotes?|bonus)\b', caseSensitive: false))));
      expect(field(block(apple, lang), 'description'), full, reason: 'the same in both stores');
      expect(field(block(apple, lang), 'whats_new'), block(play('whats_new'), lang));
    });
  }

  test('Apple’s privacy file is in the app and in the Share extension', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect('/* PrivacyInfo.xcprivacy in Resources */,'.allMatches(project), hasLength(2));
    for (final (dir, reasons) in [('Runner', ['1C8F.1', 'C617.1']), ('TalkBieShare', ['1C8F.1'])]) {
      final file = File('ios/$dir/PrivacyInfo.xcprivacy').readAsStringSync();
      for (final r in reasons) {
        expect(file, contains('<string>$r</string>'), reason: dir);
      }
      expect(file, contains('<key>NSPrivacyTracking</key>\n\t<false/>'), reason: 'no tracking: $dir');
    }
  });
}
