import 'package:flutter/material.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_arrive.dart';
import 'oc_brand.dart';

/// The big title of a form screen and its intro (28 / 600 and 15.5; A4 "Welcome back.").
class OcScreenTitle extends StatelessWidget {
  const OcScreenTitle({super.key, required this.title, this.intro, this.center = false, this.hero = false, this.soft});

  final String title;
  final String? intro;
  final bool center;

  /// the big, bold title of the sign-in screens (38 / 800)
  final bool hero;

  /// the second half of a big title, in the brand colour on its own line ("Sign in or join / in one step.")
  final String? soft;

  /// the big title style (one size, one font for both halves; only the colour changes): also the welcome page's
  static TextStyle heroStyle(Color ink) => OcType.hero().copyWith(color: ink);

  /// the intro under a big title
  static TextStyle heroIntro(Color soft) => OcType.message.copyWith(fontSize: 17, fontWeight: FontWeight.w500, height: 1.45, color: soft);

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final align = center ? TextAlign.center : TextAlign.start;
    final hasSoft = soft != null && soft!.isNotEmpty;
    final style = hero ? heroStyle(p.ink) : OcType.title.copyWith(fontSize: center ? 22 : 28, height: 1.12, letterSpacing: center ? -.2 : -.56, color: p.ink);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
      child: Column(
        crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: hasSoft ? '$title $soft' : title,
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              children: [
                OcArrive(
                  child: Text.rich(TextSpan(children: OcBrand.spans(title, style, p.action)), textAlign: align),
                ),
                // (the second half arrives right after the first: one size, one font, the brand colour)
                if (hasSoft)
                  OcArrive(
                    index: 1,
                    child: Text.rich(TextSpan(children: OcBrand.spans(soft!, style.copyWith(color: p.action), p.action)), textAlign: align),
                  ),
              ],
            ),
          ),
          if (intro != null && intro!.isNotEmpty) ...[
            SizedBox(height: hero ? 12 : 6),
            OcArrive(
              index: hasSoft ? 2 : 1,
              child: Text.rich(
                TextSpan(children: OcBrand.spans(intro!, hero ? heroIntro(p.inkSoft) : OcType.message.copyWith(fontSize: 15.5, height: 1.45, color: p.inkSoft), p.action)),
                textAlign: align,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
