import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

import 'oc_type.dart';

/// F6 bubble shapes.
enum OcBubbleShape { rounded, soft, pill, square }

/// F7 wallpapers behind a conversation (drawn, no image files).
enum OcWallpaper { plain, pitch, stripes, floodlit, sky, dots }

/// F8 fonts of the messages.
enum OcChatFont { club, rounded, system, readable }

/// How conversations look (F6–F8), chosen in Appearance and kept on the phone.
@immutable
class OcChatLook {
  const OcChatLook({this.bubble = OcBubbleShape.rounded, this.textScale = 1, this.wallpaper = OcWallpaper.plain, this.dimAtNight = true, this.font = OcChatFont.club});

  final OcBubbleShape bubble;

  /// 0.85 – 1.3
  final double textScale;
  final OcWallpaper wallpaper;
  final bool dimAtNight;
  final OcChatFont font;

  static const minScale = .85, maxScale = 1.3;

  /// corner radius (big) and the small corner next to the sender
  ({double r, double tail}) get radii => switch (bubble) {
        OcBubbleShape.rounded => (r: 20, tail: 6),
        OcBubbleShape.soft => (r: 14, tail: 14),
        OcBubbleShape.pill => (r: 24, tail: 24),
        OcBubbleShape.square => (r: 6, tail: 2),
      };

  /// the message text in this font and size
  TextStyle message(TextStyle base) {
    final sized = base.copyWith(fontSize: (base.fontSize ?? 16) * textScale);
    if (!OcType.useGoogleFonts) return sized;
    return switch (font) {
      OcChatFont.club => sized,
      OcChatFont.rounded => GoogleFonts.nunito(textStyle: sized),
      OcChatFont.system => sized.copyWith(fontFamily: null, fontFamilyFallback: const []),
      OcChatFont.readable => GoogleFonts.atkinsonHyperlegible(textStyle: sized.copyWith(letterSpacing: .3)),
    };
  }

  OcChatLook copyWith({OcBubbleShape? bubble, double? textScale, OcWallpaper? wallpaper, bool? dimAtNight, OcChatFont? font}) => OcChatLook(
        bubble: bubble ?? this.bubble,
        textScale: textScale ?? this.textScale,
        wallpaper: wallpaper ?? this.wallpaper,
        dimAtNight: dimAtNight ?? this.dimAtNight,
        font: font ?? this.font,
      );

  Map<String, Object> toJson() => {'b': bubble.name, 's': textScale, 'w': wallpaper.name, 'd': dimAtNight, 'f': font.name};

  static OcChatLook fromJson(Map<String, Object?> j) => OcChatLook(
        bubble: OcBubbleShape.values.asNameMap()[j['b']] ?? OcBubbleShape.rounded,
        textScale: ((j['s'] as num?)?.toDouble() ?? 1).clamp(minScale, maxScale),
        wallpaper: OcWallpaper.values.asNameMap()[j['w']] ?? OcWallpaper.plain,
        dimAtNight: j['d'] as bool? ?? true,
        font: OcChatFont.values.asNameMap()[j['f']] ?? OcChatFont.club,
      );

  @override
  bool operator ==(Object other) => other is OcChatLook && other.bubble == bubble && other.textScale == textScale && other.wallpaper == wallpaper && other.dimAtNight == dimAtNight && other.font == font;

  @override
  int get hashCode => Object.hash(bubble, textScale, wallpaper, dimAtNight, font);
}
