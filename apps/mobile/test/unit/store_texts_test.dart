// The texts of both stores: inside the stores' limits, in both languages, and with what they must say.
import 'dart:io';
import 'dart:typed_data';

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

  test('the pictures: the stores’ sizes, not see-through (Apple refuses that), no more than allowed', () {
    // width, height and colour type of a PNG, from its first bytes
    (int, int, int) of(File f) {
      final b = ByteData.sublistView(f.readAsBytesSync(), 0, 32);
      return (b.getUint32(16), b.getUint32(20), b.getUint8(25));
    }

    for (final (dir, w, h, most) in [('play/screenshots', 1080, 1920, 8), ('apple/iphone', 1320, 2868, 10), ('apple/ipad', 2064, 2752, 10)]) {
      final all = Directory('store/$dir').listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList();
      expect(all.length, inInclusiveRange(4, most), reason: dir);
      for (final f in all) {
        expect(of(f), (w, h, 2), reason: f.path);
      }
    }
    expect(of(File('store/play/feature_graphic_1024x500.png')), (1024, 500, 2));
    expect(of(File('store/play/icon_512.png')).$1, 512);
  });

  test('the words on the pictures are about chatting', () {
    for (final f in ['store/make_screenshots.py', 'store/play/make_feature_graphic.py', 'test/tool/render_store_test.dart']) {
      final words = File(f).readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).join('\n');
      expect(words, isNot(contains(RegExp(r'\b(football|scores?|match(es)?|bet|bets|betting|odds|derby|kick-off|bonus)\b', caseSensitive: false))), reason: f);
    }
  });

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
