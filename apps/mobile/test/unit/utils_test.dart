import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/utils/format.dart';
import 'package:oddsclub/utils/gradient.dart';
import 'package:oddsclub/utils/validators.dart';

void main() {
  group('OcFormat', () {
    test('time and minute', () {
      expect(OcFormat.time(DateTime(2026, 12, 13, 9, 5)), '09:05');
      expect(OcFormat.minute(67), "67'");
      expect(OcFormat.minute(45, 2), "45+2'");
      expect(OcFormat.minute(90, 0), "90'");
    });

    test('counts', () {
      expect(OcFormat.count(2184), '2,184');
      expect(OcFormat.count(999), '999');
      expect(OcFormat.count(-1234567), '-1,234,567');
      expect(OcFormat.compact(950), '950');
      expect(OcFormat.compact(1200), '1.2k');
      expect(OcFormat.compact(34000), '34k');
      expect(OcFormat.compact(1500000), '1.5M');
    });

    test('day', () {
      final now = DateTime(2026, 12, 13, 12);
      String d(DateTime t) => OcFormat.day(t, now, today: 'Today', yesterday: 'Yesterday');
      expect(d(DateTime(2026, 12, 13, 1)), 'Today');
      expect(d(DateTime(2026, 12, 12, 23)), 'Yesterday');
      expect(d(DateTime(2026, 12, 1)), '1 Dec');
      expect(d(DateTime(2025, 3, 4)), '4 Mar 2025');
    });

    test('initials', () {
      expect(OcFormat.initials('Ana Ruiz'), 'AR');
      expect(OcFormat.initials('ana'), 'AN');
      expect(OcFormat.initials('  '), '?');
      expect(OcFormat.initials('Jean Paul Martin'), 'JM');
    });
  });

  group('OcGradient', () {
    test('parses the stored format only', () {
      const v = 'linear-gradient(135deg, #ff7a59, #ff3d77)';
      expect(OcGradient.isValid(v), isTrue);
      expect(OcGradient.parse(v)!.colors.length, 2);
      expect(OcGradient.firstColor(v)!.toARGB32(), 0xFFFF7A59);
      expect(OcGradient.parse('red'), isNull);
      expect(OcGradient.isValid(null), isFalse);
    });

    test('random values are valid and repeatable with a seed', () {
      for (var i = 0; i < 50; i++) {
        expect(OcGradient.isValid(OcGradient.random(Random(i))), isTrue);
      }
      expect(OcGradient.random(Random(7)), OcGradient.random(Random(7)));
      for (final c in OcGradient.roomColors) {
        expect(OcGradient.isValid(c), isTrue, reason: c);
      }
    });
  });

  group('OcValidators (same rules as the server)', () {
    test('email', () {
      expect(OcValidators.email('ana@oddsclub.test'), isNull);
      expect(OcValidators.email(' Ana@Example.COM '), isNull);
      expect(OcValidators.email('ana@x'), 'auth.err.email');
      expect(OcValidators.email('a b@c.de'), 'auth.err.email');
    });

    test('name', () {
      expect(OcValidators.name('Ana'), isNull);
      expect(OcValidators.name("O'Neil-Smith"), isNull);
      expect(OcValidators.name('Zoë 7'), isNull);
      expect(OcValidators.name('A'), 'auth.err.username');
      expect(OcValidators.name('-ana'), 'auth.err.username');
      expect(OcValidators.name('a' * 25), 'auth.err.username');
      expect(OcValidators.cleanName('  Ana    Ruiz '), 'Ana Ruiz');
    });

    test('password', () {
      expect(OcValidators.password('1234567'), 'auth.err.password');
      expect(OcValidators.password('12345678'), isNull);
    });
  });
}
