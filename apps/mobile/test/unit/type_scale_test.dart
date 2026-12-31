import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/ui/common/theme/oc_type.dart';

/// The owner's rule: text as big and as heavy as WhatsApp's, on every screen. So one scale (OcType), no size of its own
/// anywhere, and nothing thinner than medium.
void main() {
  Iterable<(String, String)> lines() sync* {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('.g.dart') || f.path.contains('/common/theme/')) continue;
      final all = f.readAsLinesSync();
      for (final (i, l) in all.indexed) {
        yield ('${f.path}:${i + 1}', l);
      }
    }
  }

  test('no screen sets a text size of its own (an emoji, or letters drawn to fit a picture, may)', () {
    final fits = RegExp(r'fontSize: (size|w|width|widget\.size|size\.width) \*');   // initials, crests, stickers, text on a photo
    final emoji = RegExp(r'Text(Span)?\((e|r\.emoji|list\[i\]\.reaction!|(text: )?char(, textScaler: TextScaler\.noScaling, maxLines: 1)?), style: (const )?TextStyle\(fontSize:');
    expect([for (final (at, l) in lines()) if (l.contains('fontSize:') && !fits.hasMatch(l) && !emoji.hasMatch(l)) at], isEmpty);
  });

  test('nothing thinner than medium, and bold is the real bold', () {
    expect([for (final (at, l) in lines()) if (RegExp(r'FontWeight\.(w[1-4]00|w600|normal|bold)').hasMatch(l)) at], isEmpty);
    // (google_fonts names a family per weight: a copyWith to bold keeps the thin letters)
    expect([for (final (at, l) in lines()) if (l.contains('GoogleFonts.')) at], isEmpty);
    final scale = [OcType.display, OcType.big, OcType.title, OcType.heading, OcType.name, OcType.row, OcType.message, OcType.button, OcType.body, OcType.small, OcType.meta, OcType.tiny, OcType.label, OcType.badge];
    expect(scale.map((s) => s.fontFamily).toSet(), {'Sofia Sans'});
    expect(scale.every((s) => s.fontWeight!.value >= FontWeight.w500.value), isTrue);
    expect([OcType.message.fontSize, OcType.name.fontSize], [greaterThanOrEqualTo(18.5), greaterThanOrEqualTo(19.5)]);
  });

  test('every font file is named in pubspec.yaml with its weight', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    const weights = {'Regular': 400, 'Medium': 500, 'SemiBold': 600, 'Bold': 700, 'ExtraBold': 800};
    for (final f in Directory('assets/google_fonts').listSync().whereType<File>().where((f) => f.path.endsWith('.ttf'))) {
      final weight = weights[RegExp(r'-(\w+)\.ttf$').firstMatch(f.path)!.group(1)];
      expect(pubspec, contains(RegExp('asset: ${RegExp.escape(f.path)}\\s+weight: $weight')), reason: f.path);
    }
  });
}
