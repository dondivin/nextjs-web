import 'dart:math' as math;
import 'dart:ui';

/// A colour as the eye sees it (OKLCH): how light, how strong, which hue. Mixing or turning a hue there stays clean, where RGB
/// goes grey on the way.
typedef OcHue = ({double l, double c, double h});

double _lin(double v) => v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
double _gam(double v) => v <= .0031308 ? v * 12.92 : 1.055 * math.pow(v, 1 / 2.4) - .055;
double _root(double v) => math.pow(v, 1 / 3).toDouble();

OcHue ocHue(Color x) {
  final r = _lin(x.r), g = _lin(x.g), b = _lin(x.b);
  final l = _root(.4122214708 * r + .5363325363 * g + .0514459929 * b), m = _root(.2119034982 * r + .6806995451 * g + .1073969566 * b), s = _root(.0883024619 * r + .2817188376 * g + .6299787005 * b);
  final a = 1.9779984951 * l - 2.4285922050 * m + .4505937099 * s, bb = .0259040371 * l + .7827717662 * m - .8086757660 * s;
  return (l: .2104542553 * l + .7936177850 * m - .0040720468 * s, c: math.sqrt(a * a + bb * bb), h: math.atan2(bb, a) * 180 / math.pi);
}

/// back to a colour of the screen; one it can't show gets paler, never another hue
Color ocOfHue(OcHue x) {
  for (var c = x.c; ; c -= .005) {
    final a = c * math.cos(x.h * math.pi / 180), b = c * math.sin(x.h * math.pi / 180);
    double cube(double v) => v * v * v;
    final l = cube(x.l + .3963377774 * a + .2158037573 * b), m = cube(x.l - .1055613458 * a - .0638541728 * b), s = cube(x.l - .0894841775 * a - 1.2914855480 * b);
    final rgb = [4.0767416621 * l - 3.3077115913 * m + .2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - .3413193965 * s, -.0041960863 * l - .7034186147 * m + 1.7076147010 * s];
    if (c <= 0 || rgb.every((v) => v >= -.0005 && v <= 1.0005)) {
      final [r, g, bl] = [for (final v in rgb) _gam(v.clamp(0.0, 1.0)).clamp(0.0, 1.0)];
      return Color.from(alpha: 1, red: r, green: g, blue: bl);
    }
  }
}

/// The hues that go with [of], [by] degrees further: towards blue, and a blue one on towards violet. (Green: teal, then blue;
/// claret: magenta, then violet; violet: pink, and no further: what comes after is brown at night.)
double ocNextHue(OcHue of, double by) {
  final way = (265 - of.h + 540) % 360 - 180;
  final h = (of.h + 360) % 360;
  return way.abs() < 60 ? math.min(h + by, math.max(h, 355)) : way > 0 ? h + by : h - by;
}
