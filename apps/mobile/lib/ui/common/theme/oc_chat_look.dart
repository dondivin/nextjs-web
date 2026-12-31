import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'oc_chat_themes.g.dart';
import 'oc_palette.dart';

/// F6 bubble shapes, in the order they are offered: ours, the website's seven (docs/CHAT-MOBILE-API.md §12), two quieter
/// ones, then none at all: lines under each other, with who wrote them. How each is drawn: oc_bubble_style.dart. (The names are kept on the phones: never rename one.)
enum OcBubbleShape {
  rounded, classic, curl, pill, card, outline, comic, leaf, soft, square, lines;

  /// the ones to choose from. Soft was Rounded with a slightly different corner: who has it keeps it, it isn't offered any more
  static List<OcBubbleShape> offered({OcBubbleShape? has}) => [for (final b in values) if (b != soft || has == soft) b];
}

/// F7 patterns behind a conversation (drawn, no image files). (The names are kept on the phones: never rename one.)
enum OcWallpaper { plain, pitch, stripes, floodlit, sky, dots, doodle }

/// The looks of a chat, as the website had them: its own colours for the chat alone (the rest of the app keeps the app's
/// theme), and the bubbles and the wallpaper that go with them. Made from the design: oc_chat_themes.g.dart.
@immutable
class OcChatTheme {
  const OcChatTheme({required this.id, this.palette, required this.bubble, required this.wallpaper});

  /// the chat looks like the rest of the app
  /// (its bubbles have a tail, like WhatsApp's: owner, 2026-12-31)
  static const app = OcChatTheme(id: 'app', bubble: OcBubbleShape.classic, wallpaper: OcWallpaper.plain);

  /// all of them, the app's own first
  static List<OcChatTheme> get all => [app, for (final id in ocChatThemes.keys) of(id)];
  static OcChatTheme of(String? id) => (id == 'navy' ? team : null) ?? ocChatThemes[id] ?? app;

  /// Navy in the colours the team set in the back office (kept up to date by ThemeService); null: as the design has it
  static OcChatTheme? team;

  /// from `theme` of the server's configuration, which also makes sure that everything can be read. Null when a colour is
  /// missing or can't be read (an older server): never a half-changed theme.
  static OcChatTheme? fromServer(Map<String, Object?> j) {
    final base = ocChatThemes['navy']!, b = base.palette!;
    try {
      Color c(String token) {
        final h = RegExp(r'^#([0-9A-Fa-f]{6})([0-9A-Fa-f]{2})?$').firstMatch(j[token]! as String)!;
        return Color(int.parse('${h[2] ?? 'FF'}${h[1]}', radix: 16));
      }

      return OcChatTheme(
        id: base.id,
        bubble: OcBubbleShape.values.asNameMap()[j['bubble']] ?? base.bubble,
        wallpaper: OcWallpaper.values.asNameMap()[j['wallpaper']] ?? base.wallpaper,
        palette: OcPalette(
          id: b.id, label: b.label, subtitle: b.subtitle, dark: j['dark']! as bool, nightId: null,
          ground: c('--g'), wash: c('--w'), card: c('--c'), soft: c('--c2'), ink: c('--i'), inkSoft: c('--i2'), action: c('--a'), onAction: c('--oa'),
          line: c('--ln'), off: c('--off'), bad: c('--bad'), ok: c('--ok'), myBubble: OcPaint.color(c('--mb')), myText: c('--mt'), myMeta: c('--mm'),
          theirBubble: c('--tb'), dock: c('--dk'), tick: c('--tk'),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  final String id;

  /// null: the colours of the app
  final OcPalette? palette;
  final OcBubbleShape bubble;
  final OcWallpaper wallpaper;
}

/// What is behind a conversation: the chat theme's own, a pattern, one colour, or a picture (my own photo, or one of the team's) with how much
/// it is darkened. For all chats in [OcChatLook], for one chat in WallpaperService.
@immutable
class OcWall {
  const OcWall._() : pattern = null, colour = null, file = null, team = null, tile = false, dim = 0;
  const OcWall.pattern(OcWallpaper this.pattern) : colour = null, file = null, team = null, tile = false, dim = 0;
  const OcWall.colour(int this.colour) : pattern = null, file = null, team = null, tile = false, dim = 0;

  /// [file]: its name in WallpaperService's folder (never the whole path: iOS moves the app's folder). [team]: which of
  /// the team's it is. [tile]: small, repeated.
  const OcWall.picture(String this.file, {this.team, this.tile = false, this.dim = 0}) : pattern = null, colour = null;

  /// the one that goes with the chat theme ([OcChatLook.paper] is what is drawn)
  static const own = OcWall._();
  static const plain = OcWall.pattern(OcWallpaper.plain);

  /// the colours offered: light ones, then dark ones
  static const colours = [0xFFEFE7DC, 0xFFDDEEDF, 0xFFD8E7F5, 0xFFF6DFE5, 0xFFE8DFF4, 0xFFFBEFCB, 0xFF243244, 0xFF12372A, 0xFF3D1F2C, 0xFF2C2347, 0xFF3A3A3D, 0xFF0E0E10];

  /// how dark a picture can be made
  static const maxDim = .8;

  final OcWallpaper? pattern;
  final int? colour;
  final String? file, team;
  final bool tile;

  /// 0 – [maxDim]
  final double dim;

  bool get isOwn => pattern == null && colour == null && file == null;
  bool get isPlain => pattern == OcWallpaper.plain;
  OcWall darker(double dim) => file == null ? this : OcWall.picture(file!, team: team, tile: tile, dim: dim.clamp(0, maxDim));

  /// (a pattern stays the word it always was)
  Object toJson() => isOwn ? 'own' : pattern?.name ?? {'c': ?colour, 'f': ?file, 't': ?team, if (tile) 'r': true, if (dim > 0) 'd': dim};

  static OcWall fromJson(Object? j) {
    if (j == 'own') return own;
    if (j is Map) {
      if (j['c'] case final int c) return OcWall.colour(c);
      // (only a plain name: it becomes part of a path)
      if (j['f'] case final String f when RegExp(r'^[A-Za-z0-9_.-]+$').hasMatch(f)) {
        return OcWall.picture(f, team: j['t'] as String?, tile: j['r'] == true, dim: ((j['d'] as num?) ?? 0).toDouble().clamp(0, maxDim));
      }
    }
    return OcWall.pattern(OcWallpaper.values.asNameMap()[j] ?? OcWallpaper.plain);
  }

  @override
  bool operator ==(Object other) => other is OcWall && other.pattern == pattern && other.colour == colour && other.file == file && other.team == team && other.tile == tile && other.dim == dim;

  @override
  int get hashCode => Object.hash(pattern, colour, file, team, tile, dim);
}

/// F8 fonts of the messages: ours, the phone's, two easy ones, then the website's. All are in the app (pubspec `fonts:`),
/// so they show without a connection. (The names are kept on the phones: never rename one.)
enum OcChatFont {
  club(),
  rounded(family: 'Nunito'),
  system(scale: .92),
  readable(family: 'Atkinson Hyperlegible', spacing: .3),
  inter(family: 'Inter', scale: .9),
  poppins(family: 'Poppins', scale: .89),
  fredoka(family: 'Fredoka', scale: .98),
  oswald(family: 'Oswald', scale: .93),
  exo(family: 'Exo 2'),
  merriweather(family: 'Merriweather', scale: .88),
  playfair(family: 'Playfair Display', scale: .96),
  spacemono(family: 'Space Mono', scale: .9),
  patrick(family: 'Patrick Hand', scale: 1.08);

  const OcChatFont({this.family, this.scale = 1, this.spacing = 0});

  final String? family;

  /// so that every font looks as big as ours at the same text size (their small letters differ by a fifth)
  final double scale;
  final double spacing;

  /// [base] (one of OcType's) in this font. Ours is drawn thin: its medium is the others' regular.
  TextStyle on(TextStyle base) => this == club
      ? base
      : base.copyWith(
          // (the phone's is named: a style without a family takes the app's own from the theme)
          fontFamily: family ?? (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS ? 'CupertinoSystemText' : 'Roboto'),
          fontSize: (base.fontSize ?? 16) * scale,
          fontWeight: (base.fontWeight ?? FontWeight.w400).value >= 600 ? FontWeight.w700 : FontWeight.w400,
          letterSpacing: spacing,
        );
}

/// How conversations look (F6–F8), chosen in Appearance and kept on the phone.
@immutable
class OcChatLook {
  const OcChatLook({this.theme = 'app', this.bubble, this.textScale = 1, this.wall = OcWall.own, this.dimAtNight = true, this.font = OcChatFont.club});

  /// the chat theme (an id of [OcChatTheme.all]) of every chat that has none of its own
  final String theme;

  /// the shape that was picked; null: the chat theme's own ([shape] is what is drawn)
  final OcBubbleShape? bubble;

  /// 0.85 – 1.6
  final double textScale;

  /// behind every chat that has none of its own
  final OcWall wall;
  final bool dimAtNight;
  final OcChatFont font;

  static const minScale = .85, maxScale = 1.6;

  OcChatTheme get chat => OcChatTheme.of(theme);
  OcBubbleShape get shape => bubble ?? chat.bubble;
  OcWall get paper => wall.isOwn ? OcWall.pattern(chat.wallpaper) : wall;

  /// the message text in this font and size
  TextStyle message(TextStyle base) => typed(base.copyWith(fontSize: (base.fontSize ?? 16) * textScale));

  /// what is being written: in this font
  TextStyle typed(TextStyle base) => font.on(base);

  OcChatLook copyWith({String? theme, OcBubbleShape? Function()? bubble, double? textScale, OcWall? wall, bool? dimAtNight, OcChatFont? font}) => OcChatLook(
        theme: theme ?? this.theme,
        bubble: bubble == null ? this.bubble : bubble(),
        textScale: textScale ?? this.textScale,
        wall: wall ?? this.wall,
        dimAtNight: dimAtNight ?? this.dimAtNight,
        font: font ?? this.font,
      );

  Map<String, Object> toJson() => {'t': theme, 'b': ?bubble?.name, 's': textScale, 'w': wall.toJson(), 'd': dimAtNight, 'f': font.name};

  static OcChatLook fromJson(Map<String, Object?> j) {
    // (kept before there were chat themes: what everybody had by default is now "the theme's own")
    final old = !j.containsKey('t');
    final bubble = OcBubbleShape.values.asNameMap()[j['b']], wall = j['w'] == null ? OcWall.own : OcWall.fromJson(j['w']);
    return OcChatLook(
      theme: OcChatTheme.of(j['t'] as String?).id,
      bubble: old && bubble == OcBubbleShape.rounded ? null : bubble,
      textScale: ((j['s'] as num?)?.toDouble() ?? 1).clamp(minScale, maxScale),
      wall: old && wall.isPlain ? OcWall.own : wall,
      dimAtNight: j['d'] as bool? ?? true,
      font: OcChatFont.values.asNameMap()[j['f']] ?? OcChatFont.club,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OcChatLook && other.theme == theme && other.bubble == bubble && other.textScale == textScale && other.wall == wall && other.dimAtNight == dimAtNight && other.font == font;

  @override
  int get hashCode => Object.hash(theme, bubble, textScale, wall, dimAtNight, font);
}
