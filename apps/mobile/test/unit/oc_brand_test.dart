import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/ui/widgets/common/oc_brand.dart';

void main() {
  const base = TextStyle(color: Color(0xFF111111));
  const accent = Color(0xFF1F7A3D);

  test('"Bie" of TalkBie takes the accent colour, the rest keeps the style', () {
    final s = OcBrand.spans('Join TalkBie now', base, accent).cast<TextSpan>();
    expect(s.map((e) => e.text).join(), 'Join TalkBie now');
    final bie = s.firstWhere((e) => e.text == 'Bie');
    expect(bie.style!.color, accent);
    expect(s.firstWhere((e) => e.text == 'Talk').style!.color, base.color);
    expect(s.first.style!.color, base.color);
  });

  test('a text without the name stays one piece; only the name is found, not a piece of an address', () {
    expect(OcBrand.spans('Hello', base, accent), hasLength(1));
    expect(['TalkBie', 'TALKBIE', 'on TalkBie.', 'TalkBie’s'].every(OcBrand.has), isTrue);
    expect(['ana@talkbie.app', 'ana@TalkBie.app', 'talkbie.app/join', 'https://TalkBie.app', 'TalkBie@mail.com', 'talkbie'].any(OcBrand.has), isFalse);
    expect(OcBrand.has('Talk'), isFalse);
    expect(OcBrand.spans('TalkBie, TalkBie', base, accent).whereType<TextSpan>().where((e) => e.text == 'Bie'), hasLength(2));
  });
}
