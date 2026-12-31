import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The owner's rule (2026-12-31): words to know are plain words, as in WhatsApp and Telegram. No box with a coloured edge and an icon.
void main() {
  final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));

  test('no coloured edge on a card (only the stripe of an answered message has one)', () {
    final edge = RegExp(r'Border\(\s*(left|right)\s*:|BorderDirectional\(\s*(start|end)\s*:');
    expect([for (final f in files) if (edge.hasMatch(f.readAsStringSync()) && !f.path.endsWith('oc_bubble.dart')) f.path], isEmpty);
  });

  test('the pieces that say something have no icon and no edge', () {
    final notice = File('lib/ui/widgets/common/oc_notice.dart').readAsStringSync();
    expect(notice, isNot(contains('Icon')));
    expect(notice, isNot(contains('OcSurface(')));
    expect(File('lib/ui/widgets/common/oc_page_note.dart').readAsStringSync(), isNot(contains('Icon(')));
  });
}
