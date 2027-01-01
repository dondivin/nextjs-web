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
      for (final m in RegExp(r"\b(?:t\(|word\(|roomText\([^']*)'([A-Za-z0-9_]+\.[A-Za-z0-9_.]*[A-Za-z0-9_])'").allMatches(f.readAsStringSync())) {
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

  // a group has members who join, a channel has followers: what a channel says differently is `<key>.channel`
  test('a text a channel says in its own words is never asked for without saying which of the two it is', () {
    final server = File('../api/src/i18n/strings.ts').readAsStringSync();
    final keys = [for (final m in RegExp(r"^\s*'([^']+)':", multiLine: true).allMatches(server)) m.group(1)!];
    const notTwins = {'push', 'rooms.kind', 'groups.kind', 'groups.gate', 'groups.err', 'app.invited'};   // (where "channel" is one of several names)
    final twins = {for (final k in keys) if (k.endsWith('.channel')) k.substring(0, k.length - 8)}..removeAll(notTwins);
    expect(twins, isNotEmpty);
    expect([for (final k in twins) if (keys.where((x) => x == k).length != 2 || keys.where((x) => x == '$k.channel').length != 2) k], isEmpty, reason: 'each in English and French, like its group text');
    const fine = {
      'rooms.err.name lib/ui/common/oc_room_form.dart',   // both are listed, to find the field of a server's error
      'groups.join lib/ui/views/appearance/appearance_view.dart',   // a button to show the colours on
      'app.joinByLink lib/ui/views/join_link/join_link_view.dart',   // the link of something that could not be looked up
      'app.invited.noName lib/ui/views/join_link/join_link_view.dart',
    };
    final bare = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('.g.dart')) continue;
      for (final (i, line) in f.readAsLinesSync().indexed) {
        for (final m in RegExp(r"'([a-z0-9]+\.[A-Za-z0-9_.]+)'").allMatches(line)) {
          if (twins.contains(m.group(1)) && !fine.contains('${m.group(1)} ${f.path}') && !line.contains(RegExp(r'\b(roomText|word)\('))) bare.add('${m.group(1)} (${f.path}:${i + 1})');
        }
      }
    }
    expect(bare, isEmpty);
  });
}
