import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Avatar and room colours, the same rules as the server and the website (packages/shared/gradient.ts):
/// one strict format, `linear-gradient(135deg, #RRGGBB, #RRGGBB)`.
abstract final class OcGradient {
  static final _re = RegExp(r'^linear-gradient\((\d{1,3})deg, (#[0-9a-fA-F]{6}), (#[0-9a-fA-F]{6})\)$');

  static bool isValid(String? v) => v != null && _re.hasMatch(v);

  /// The Flutter gradient for a stored value (null when the value is not in the format).
  static LinearGradient? parse(String? v) {
    final m = v == null ? null : _re.firstMatch(v);
    if (m == null) return null;
    // CSS: 0deg = to top, 90deg = to right
    final rad = int.parse(m[1]!) * math.pi / 180;
    final x = math.sin(rad), y = -math.cos(rad);
    return LinearGradient(begin: Alignment(-x, -y), end: Alignment(x, y), colors: [_hex(m[2]!), _hex(m[3]!)]);
  }

  /// The first colour: where one solid colour is needed (the name above a message).
  static Color? firstColor(String? v) {
    final m = v == null ? null : _re.firstMatch(v);
    return m == null ? null : _hex(m[2]!);
  }

  /// Somebody's name above their message: the first colour of their picture, else their plain colour.
  static Color? nameColor(String? gradient, String? colour) =>
      firstColor(gradient) ?? (colour != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(colour) ? _hex(colour) : null);

  /// A random, readable gradient (two neighbouring hues; white initials stay legible). Same recipe as the server.
  static String random([math.Random? rand]) {
    final r = rand ?? math.Random();
    final h1 = r.nextInt(360);
    final h2 = (h1 + 35 + r.nextInt(55)) % 360;
    const angles = [120, 135, 150, 160];
    final angle = angles[r.nextInt(4)];
    return 'linear-gradient(${angle}deg, ${hslHex(h1.toDouble(), 72 + r.nextDouble() * 12, 52 + r.nextDouble() * 6)}, ${hslHex(h2.toDouble(), 72 + r.nextDouble() * 12, 40 + r.nextDouble() * 6)})';
  }

  /// Colours offered for a group / channel picture.
  static const roomColors = [
    'linear-gradient(135deg, #3e63dd, #8e4ec6)',
    'linear-gradient(135deg, #7db342, #2e7d32)',
    'linear-gradient(135deg, #f76b15, #e5484d)',
    'linear-gradient(135deg, #0091ff, #00b8d9)',
    'linear-gradient(135deg, #e93d82, #8e4ec6)',
    'linear-gradient(135deg, #ffb224, #f76b15)',
    'linear-gradient(135deg, #12a594, #0b6e4f)',
    'linear-gradient(135deg, #6e56cf, #3e63dd)',
    'linear-gradient(135deg, #e5484d, #9b1c1c)',
    'linear-gradient(135deg, #475569, #1e293b)',
  ];

  /// hsl(h, s%, l%) → "#rrggbb" (the server's hsl2hex)
  static String hslHex(double h, double s, double l) {
    s /= 100;
    l /= 100;
    double k(int n) => (n + h / 30) % 12;
    final a = s * math.min(l, 1 - l);
    String f(int n) => (255 * (l - a * math.max(-1, math.min(k(n) - 3, math.min(9 - k(n), 1))))).round().toRadixString(16).padLeft(2, '0');
    return '#${f(0)}${f(8)}${f(4)}';
  }

  static Color _hex(String h) => Color(int.parse('FF${h.substring(1)}', radix: 16));
}
