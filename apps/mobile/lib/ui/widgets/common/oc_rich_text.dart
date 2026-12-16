import 'package:flutter/widgets.dart';

import '../../common/theme/oc_theme.dart';
import 'oc_brand.dart';

/// A server text with its markup: `**bold**` and `__em__` (em = the action colour unless [emColor] says otherwise).
/// Every translated text with markup is drawn with this (ConfigService.raw gives the markup).
class OcRichText extends StatelessWidget {
  const OcRichText(this.markup, {super.key, required this.style, this.emColor, this.textAlign = TextAlign.start});

  final String markup;
  final TextStyle style;
  final Color? emColor;
  final TextAlign textAlign;

  /// the pieces of [markup]: (text, bold, em)
  static List<(String, bool, bool)> parse(String markup) {
    final out = <(String, bool, bool)>[];
    var bold = false, em = false;
    final buf = StringBuffer();
    void flush() {
      if (buf.isNotEmpty) out.add((buf.toString(), bold, em));
      buf.clear();
    }
    for (var i = 0; i < markup.length; i++) {
      final two = i + 1 < markup.length ? markup.substring(i, i + 2) : '';
      if (two == '**' || two == '__') {
        flush();
        if (two == '**') {
          bold = !bold;
        } else {
          em = !em;
        }
        i++;
        continue;
      }
      buf.write(markup[i]);
    }
    flush();
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final brand = context.oc.action;
    return Text.rich(
      TextSpan(children: [
        for (final (text, bold, em) in parse(markup))
          ...OcBrand.spans(text, style.copyWith(fontWeight: bold ? FontWeight.w700 : null, color: em ? (emColor ?? style.color) : null), brand),
      ]),
      textAlign: textAlign,
    );
  }
}
