import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every text comes from the server. A key the server doesn't have shows raw on the screen ("app.retry"), so each key
/// written in the app must be in the server's list, once in English and once in French.
void main() {
  test('every text the app asks for exists on the server, in both languages', () {
    final server = File('../api/src/i18n/strings.ts').readAsStringSync();
    final count = <String, int>{};
    for (final m in RegExp(r"^\s*'([^']+)':", multiLine: true).allMatches(server)) {
      count[m.group(1)!] = (count[m.group(1)!] ?? 0) + 1;
    }
    final missing = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('.g.dart')) continue;
      for (final m in RegExp(r"\bt\('([A-Za-z0-9_]+\.[A-Za-z0-9_.]*[A-Za-z0-9_])'").allMatches(f.readAsStringSync())) {
        if ((count[m.group(1)!] ?? 0) < 2) missing.add('${m.group(1)} (${f.path})');
      }
    }
    expect(missing, isEmpty);
  });

  test('a text with a value in it ("up to {n} rooms") is never asked for without the value', () {
    final texts = (jsonDecode(File('test/fixtures/config_en.json').readAsStringSync()) as Map<String, Object?>)['strings']! as Map<String, Object?>;
    final raw = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('.g.dart')) continue;
      for (final m in RegExp(r"\bt\('([\w.]+)'\)").allMatches(f.readAsStringSync())) {
        if (RegExp(r'\{\w+\}').hasMatch('${texts[m.group(1)!] ?? ''}')) raw.add('${m.group(1)} (${f.path})');
      }
    }
    expect(raw, isEmpty);
  });
}
