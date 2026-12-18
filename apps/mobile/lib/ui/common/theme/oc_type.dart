import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

/// Type of the design (§4.4): Sofia Sans for text, Sofia Sans Extra Condensed for scores, minutes and big numbers, IBM Plex Sans for the big start titles.
/// Times and scores use tabular figures so they don't jump. Colours are not set here: they come from the theme.
/// Fonts: shipped in assets/google_fonts/ (OFL); a weight or family that isn't there is downloaded once by google_fonts.
abstract final class OcType {
  static const _tabular = [FontFeature.tabularFigures()];

  /// false in tests: plain styles with the family name, so no font is looked up
  static bool useGoogleFonts = true;

  static TextStyle _text(double size, FontWeight weight, {double height = 1.25, double spacing = 0}) => useGoogleFonts
      ? GoogleFonts.sofiaSans(fontSize: size, fontWeight: weight, height: height, letterSpacing: spacing)
      : TextStyle(fontFamily: 'Sofia Sans', fontSize: size, fontWeight: weight, height: height, letterSpacing: spacing);

  /// The big title of the start page and the sign-in screens: IBM Plex Sans, bold, tight lines (both halves of a
  /// two-tone title use it, only the colour differs).
  static TextStyle hero({double size = 38, FontWeight weight = FontWeight.w700}) => useGoogleFonts
      ? GoogleFonts.ibmPlexSans(fontSize: size, fontWeight: weight, height: 1.12, letterSpacing: -.9)
      : TextStyle(fontFamily: 'IBM Plex Sans', fontSize: size, fontWeight: weight, height: 1.12, letterSpacing: -.9);

  /// 34 / 600 — screen titles on start screens
  static TextStyle get display => _text(34, FontWeight.w600, height: 1.1, spacing: -.6);

  /// 24 / 600 — headers
  static TextStyle get title => _text(24, FontWeight.w600, height: 1.15, spacing: -.3);

  /// 18 / 600 — section titles, names in headers
  static TextStyle get heading => _text(18, FontWeight.w600);

  /// 16.5 / 400 — messages and body text
  static TextStyle get message => _text(16.5, FontWeight.w400, height: 1.35);

  /// 16 / 600 — buttons
  static TextStyle get button => _text(16, FontWeight.w600, height: 1);

  /// 15 / 500 — list rows, fields
  static TextStyle get body => _text(15, FontWeight.w500);

  /// 13.5 / 500 — meta: times, counts, captions (tabular figures)
  static TextStyle get meta => _text(13.5, FontWeight.w500).copyWith(fontFeatures: _tabular);

  /// 12 / 600 — badges, small labels
  static TextStyle get label => _text(12, FontWeight.w600, spacing: .2).copyWith(fontFeatures: _tabular);

  /// The fonts a story's text can have (text stories and text put on a photo or video): `sans` Sofia Sans bold
  /// (default), `condensed` Sofia Sans Extra Condensed, `plex` IBM Plex Sans bold.
  static const storyFonts = ['sans', 'condensed', 'plex'];

  static TextStyle story(String? font, double size) => switch (font) {
        'condensed' => useGoogleFonts
            ? GoogleFonts.sofiaSansExtraCondensed(fontSize: size * 1.15, fontWeight: FontWeight.w800, height: 1.1)
            : TextStyle(fontFamily: 'Sofia Sans Extra Condensed', fontSize: size * 1.15, fontWeight: FontWeight.w800, height: 1.1),
        'plex' => useGoogleFonts
            ? GoogleFonts.ibmPlexSans(fontSize: size, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -.4)
            : TextStyle(fontFamily: 'IBM Plex Sans', fontSize: size, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -.4),
        _ => _text(size, FontWeight.w700, height: 1.25),
      };

  /// big numbers: scores, minutes
  static TextStyle score([double size = 28]) => (useGoogleFonts
          ? GoogleFonts.sofiaSansExtraCondensed(fontSize: size, fontWeight: FontWeight.w800, height: 1)
          : TextStyle(fontFamily: 'Sofia Sans Extra Condensed', fontSize: size, fontWeight: FontWeight.w800, height: 1))
      .copyWith(fontFeatures: _tabular);
}
