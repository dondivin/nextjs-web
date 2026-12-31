import 'package:flutter/widgets.dart';

/// The name is written "TalkBie", and wherever the app draws it, "Bie" takes the brand colour (the action colour of the
/// theme). One place for the rule: the logo, the titles and every text with markup (OcRichText) use it.
class OcBrand {
  OcBrand._();

  // (as the name is written; not a piece of an address: ana@talkbie.app, talkbie.app/join)
  static final _name = RegExp(r'(?<![\w@./-])(Talk|TALK)(Bie|BIE)(?![\w@/-]|\.\w)');

  /// [text] as spans, with "Bie" of every "TalkBie" in [accent]; [style] is the style of all the rest
  static List<InlineSpan> spans(String text, TextStyle style, Color accent) {
    final out = <InlineSpan>[];
    var at = 0;
    for (final m in _name.allMatches(text)) {
      if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start), style: style));
      out.add(TextSpan(text: m.group(1), style: style));
      out.add(TextSpan(text: m.group(2), style: style.copyWith(color: accent)));
      at = m.end;
    }
    if (at < text.length) out.add(TextSpan(text: text.substring(at), style: style));
    return out;
  }

  /// true when [text] holds the name (so a plain Text can be swapped for a Text.rich)
  static bool has(String text) => _name.hasMatch(text);
}
