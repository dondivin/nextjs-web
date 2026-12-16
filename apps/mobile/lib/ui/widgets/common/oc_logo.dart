import 'package:flutter/material.dart';

import '../../common/theme/oc_type.dart';
import '../../common/theme/oc_theme.dart';
import 'oc_arrive.dart';
import 'oc_brand.dart';

/// The TalkBie mark (two interlocking speech bubbles, assets/brand/talkbie_mark.png: white on transparent, tinted with [bubble]), and the word next to it.
class OcLogo extends StatelessWidget {
  const OcLogo({super.key, this.size = 32, required this.bubble, this.marks, this.word, this.wordColor, this.wordSize, this.label = 'TalkBie'});

  final double size;
  final Color bubble;
  /// kept for the old call sites (the mark was a bubble with marks inside); the new mark is one colour
  final Color? marks;

  /// the name next to the mark (A3 header) or under it (A1)
  final String? word;
  final Color? wordColor;
  final double? wordSize;
  final String label;

  @override
  Widget build(BuildContext context) {
    final mark = Image.asset('assets/brand/talkbie_mark.png', height: size, color: bubble, colorBlendMode: BlendMode.srcIn, filterQuality: FilterQuality.high, excludeFromSemantics: true);
    if (word == null) return Semantics(label: label, image: true, child: mark);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        mark,
        SizedBox(width: size * .25),
        Flexible(child: Text.rich(TextSpan(children: OcBrand.spans(word!, OcType.score(wordSize ?? size * .7).copyWith(color: wordColor ?? bubble, height: .9), bubble)), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }
}

/// The logo for the top of the sign-in screens (OcPage.art): the mark and the name, arriving first.
class OcBrandHeader extends StatelessWidget {
  const OcBrandHeader({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcArrive(child: OcLogo(size: 60, bubble: p.action, word: name, wordColor: p.ink, wordSize: 38, label: name));
  }
}
