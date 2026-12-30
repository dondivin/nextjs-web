import 'package:flutter/widgets.dart';

/// Type of the design (§4.4): Sofia Sans for text, Sofia Sans Extra Condensed for scores, minutes and big numbers, IBM Plex Sans for the big start titles.
/// Times and scores use tabular figures so they don't jump. Colours are not set here: they come from the theme.
/// Fonts: shipped in assets/google_fonts/ (OFL) and named in pubspec.yaml under `fonts:`.
abstract final class OcType {
  static const _tabular = [FontFeature.tabularFigures()];

  // One family with its real weights (pubspec `fonts:`), so `copyWith(fontWeight: …)` draws the real bold. (google_fonts
  // names a family per weight, "SofiaSans_500": there a copyWith kept the medium letters.)
  static TextStyle _text(double size, FontWeight weight, {double height = 1.25, double spacing = 0}) =>
      TextStyle(fontFamily: 'Sofia Sans', fontSize: size, fontWeight: weight, height: height, letterSpacing: spacing);

  /// The big title of the start page and the sign-in screens: IBM Plex Sans, bold, tight lines (both halves of a
  /// two-tone title use it, only the colour differs).
  static TextStyle hero({double size = 38, FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontFamily: 'IBM Plex Sans', fontSize: size, fontWeight: weight, height: 1.12, letterSpacing: -.9);

  // The scale: as big and as heavy to the eye as WhatsApp's text. Sofia Sans draws smaller and thinner than the fonts of
  // Android and iPhone at the same numbers (letters 8% and 4% smaller), so ours are higher: 18.5 here looks like 17 there, medium like
  // their regular, bold like their semi-bold. Nothing is thinner than medium. Screens never set a size of their own
  // (test/unit/type_scale_test.dart).

  /// 36 / 800 — screen titles on start screens
  static TextStyle get display => _text(36, FontWeight.w800, height: 1.1, spacing: -.6);

  /// 30 / 700 — the title of a page that is about one thing
  static TextStyle get big => _text(30, FontWeight.w700, height: 1.12, spacing: -.5);

  /// 26 / 700 — headers
  static TextStyle get title => _text(26, FontWeight.w700, height: 1.15, spacing: -.3);

  /// 21 / 700 — section titles, titles of dialogs and sheets
  static TextStyle get heading => _text(21, FontWeight.w700);

  /// 19.5 / 700 — names: of a chat, a person
  static TextStyle get name => _text(19.5, FontWeight.w700);

  /// 18.5 / 600 — a line to tap that is not a name: settings, menus
  static TextStyle get row => _text(18.5, FontWeight.w600);

  /// 18.5 / 500 — messages, and what is typed
  static TextStyle get message => _text(18.5, FontWeight.w500, height: 1.32);

  /// 18 / 700 — buttons
  static TextStyle get button => _text(18, FontWeight.w700, height: 1);

  /// 18 / 500 — body text, fields
  static TextStyle get body => _text(18, FontWeight.w500);

  /// 17 / 500 — the second line of a row, notices, chips
  static TextStyle get small => _text(17, FontWeight.w500);

  /// 15.5 / 500 — meta: counts, captions (tabular figures)
  static TextStyle get meta => _text(15.5, FontWeight.w500).copyWith(fontFeatures: _tabular);

  /// 14.5 / 500 — the time in a bubble, a word under an icon
  static TextStyle get tiny => _text(14.5, FontWeight.w500).copyWith(fontFeatures: _tabular);

  /// 14.5 / 700 — small labels
  static TextStyle get label => _text(14.5, FontWeight.w700, spacing: .1).copyWith(fontFeatures: _tabular);

  /// 12 / 700 — a word or number inside a small shape (a badge, a shirt number)
  static TextStyle get badge => _text(12, FontWeight.w700, spacing: .1).copyWith(fontFeatures: _tabular);

  /// how high one line of [style] is at the phone's text size: for a strip that must have a height
  static double lineOf(BuildContext context, TextStyle style) => MediaQuery.textScalerOf(context).scale(style.fontSize!) * (style.height ?? 1.25);

  /// The fonts a story's text can have (text stories and text put on a photo or video): `sans` Sofia Sans bold
  /// (default), `condensed` Sofia Sans Extra Condensed, `plex` IBM Plex Sans bold.
  static const storyFonts = ['sans', 'condensed', 'plex'];

  static TextStyle story(String? font, double size) => switch (font) {
        'condensed' => TextStyle(fontFamily: _condensed, fontSize: size * 1.15, fontWeight: FontWeight.w800, height: 1.1),
        'plex' => TextStyle(fontFamily: 'IBM Plex Sans', fontSize: size, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -.4),
        _ => _text(size, FontWeight.w700, height: 1.25),
      };

  static const _condensed = 'Sofia Sans Extra Condensed';

  /// big numbers: scores, minutes
  static TextStyle score([double size = 28]) =>
      TextStyle(fontFamily: _condensed, fontSize: size, fontWeight: FontWeight.w800, height: 1, fontFeatures: _tabular);
}
