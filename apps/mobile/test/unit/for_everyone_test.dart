// TalkBie is for everyone, like any chat app (owner, 2026-12-30): betting belongs to the website. No text the app shows, in
// English or in French, may speak of odds, bookmakers, bonuses or an 18+ limit.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no betting in the texts the app shows, in both languages', () {
    final code = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && !f.path.contains('/generated/')) f.readAsStringSync(),
    ].join('\n');
    // whole keys, and the starts of keys put together in the code: t('md.${x}')
    final keys = {for (final m in RegExp(r"'([a-zA-Z]+(?:\.\w+)+)'").allMatches(code)) m[1]!};
    final starts = {for (final m in RegExp(r"'([a-zA-Z]+(?:\.\w+)*\.)\$").allMatches(code)) m[1]!, 'chat.', 'rule.', 'pm.', 'mail.', 'push.', 'auth.', 'rooms.'};   // (the last ones: what the server writes)
    // version 1.0.1 of the app still asks the server for these; this one must not
    const old = {'app.odds', 'app.wonOdds', 'app.drawOdds', 'app.breakHideOdds'};
    expect(keys.intersection(old), isEmpty);
    final betting = RegExp(
        r'18\s?\+|\bodds\b|\bcotes?\b|\bbet(s|ting)?\b|\bparis?\b|gambl|bookmak|\b1x ?bet|\bbonus\b|\bdeposits?\b|dépôts?|\bpartners?\b|partenaire|official promo|promo officiel|\bpronos?\b|\btips\b|\btickets\b|match rooms|SITE_URL',
        caseSensitive: false);
    var read = 0;
    final wrong = <String>[];
    for (final line in File('../api/src/i18n/strings.ts').readAsLinesSync()) {
      final m = RegExp(r"^\s*'([\w.]+)':\s*(.+?),?$").firstMatch(line);
      if (m == null || old.contains(m[1]) || !(keys.contains(m[1]) || starts.any((s) => m[1]!.startsWith(s)))) continue;
      read++;
      if (betting.hasMatch(m[2]!)) wrong.add('${m[1]}: ${m[2]}');
    }
    expect(read, greaterThan(1500), reason: 'the texts were really read');
    // the Terms and agreements, which the seed puts in the database
    final terms = File('../api/src/seed/terms.ts').readAsLinesSync().where((l) => !l.trimLeft().startsWith(RegExp(r'\*|/')));
    expect(terms.length, greaterThan(100));
    wrong.addAll(terms.where((l) => betting.hasMatch(l) || RegExp('foot', caseSensitive: false).hasMatch(l)));
    expect(wrong, isEmpty);
  });
}
