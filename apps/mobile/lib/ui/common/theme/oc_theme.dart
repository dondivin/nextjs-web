import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../oc_transitions.dart';
import 'oc_chat_look.dart';
import 'oc_palette.dart';
import 'oc_palettes.g.dart';
import 'oc_style.dart';
import 'oc_type.dart';

/// The chosen theme (palette) and style, available to every widget: `context.oc` (colours), `context.ocStyle`.
/// Widgets never read a colour that is not one of the palette's tokens.
@immutable
class OcTheme extends ThemeExtension<OcTheme> {
  const OcTheme({required this.palette, required this.style, this.look = const OcChatLook()});

  final OcPalette palette;
  final OcStyle style;

  /// conversations: bubbles, text size, wallpaper, font (F6–F8)
  final OcChatLook look;

  static OcTheme of(BuildContext context) => Theme.of(context).extension<OcTheme>() ?? fallback;

  static final fallback = OcTheme(palette: ocPalettes[ocDefaultPalette]!, style: OcStyle.fromId(ocDefaultStyle));

  @override
  OcTheme copyWith({OcPalette? palette, OcStyle? style, OcChatLook? look}) => OcTheme(palette: palette ?? this.palette, style: style ?? this.style, look: look ?? this.look);

  /// Another theme or night: the colours turn into the new ones. The style and the look of the chats (a slider that is
  /// being dragged, a wallpaper) are there at once.
  @override
  OcTheme lerp(OcTheme? other, double t) {
    if (other == null) return this;
    return t >= 1 || other.palette.id == palette.id ? other : other.copyWith(palette: OcPalette.lerp(palette, other.palette, t));
  }

  /// The whole Flutter theme for one palette + style: Material widgets that slip through still use our colours.
  /// the night colours of the theme here, for what lies over a dark picture (the editors, a story)
  static ThemeData nightOf(BuildContext context) => build(context.oc.dark ? context.oc : ocPalettes[context.oc.nightId] ?? context.oc, context.ocStyle);

  static ThemeData build(OcPalette p, OcStyle style, {OcChatLook look = const OcChatLook()}) {
    final scheme = ColorScheme(
      brightness: p.dark ? Brightness.dark : Brightness.light,
      primary: p.action,
      onPrimary: p.onAction,
      secondary: p.action,
      onSecondary: p.onAction,
      error: p.bad,
      onError: Colors.white,
      surface: p.card,
      onSurface: p.ink,
      surfaceContainerHighest: p.soft,
      onSurfaceVariant: p.inkSoft,
      outline: p.line,
      outlineVariant: p.line,
    );
    TextStyle ink(TextStyle s) => s.copyWith(color: p.ink);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: scheme.brightness,
      scaffoldBackgroundColor: p.ground,
      canvasColor: p.ground,
      dividerColor: p.line,
      splashFactory: NoSplash.splashFactory,
      pageTransitionsTheme: PageTransitionsTheme(builders: {for (final os in TargetPlatform.values) os: const OcPushTransitions()}),
      highlightColor: Colors.transparent,
      textSelectionTheme: TextSelectionThemeData(cursorColor: p.action, selectionColor: p.action.withValues(alpha: .25), selectionHandleColor: p.action),
      textTheme: TextTheme(
        displayLarge: ink(OcType.display),
        titleLarge: ink(OcType.title),
        titleMedium: ink(OcType.heading),
        bodyLarge: ink(OcType.message),
        bodyMedium: ink(OcType.body),
        bodySmall: OcType.meta.copyWith(color: p.inkSoft),
        labelLarge: ink(OcType.button),
        labelSmall: OcType.label.copyWith(color: p.inkSoft),
      ),
      iconTheme: IconThemeData(color: p.ink, size: 24),
      extensions: [OcTheme(palette: p, style: style, look: look)],
    );
  }
}

/// The clock, the signal and the battery at the top of the phone (and Android's bar at the bottom): dark on a light page,
/// light on a dark one.
SystemUiOverlayStyle ocBars({required bool dark}) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,   // (iPhone: how bright what is behind is)
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    );

/// A chat in its own look: everything inside reads the chat theme's colours, its bubbles, its wallpaper. With the app's
/// own theme only the look differs. [bars]: it reaches the top of the screen (a page, not a small picture of a chat).
class OcChatSkin extends StatefulWidget {
  const OcChatSkin({super.key, required this.look, required this.child, this.bars = false});

  final OcChatLook look;
  final bool bars;
  final Widget child;

  @override
  State<OcChatSkin> createState() => _OcChatSkinState();
}

class _OcChatSkinState extends State<OcChatSkin> {
  ThemeData? _outer, _data;
  OcPalette? _palette;
  OcChatLook? _look;

  @override
  Widget build(BuildContext context) {
    // (kept: a new one would draw every message again each time the chat changes)
    final outer = Theme.of(context);
    final p = widget.look.chat.palette;
    if (_data == null || _look != widget.look || !identical(_outer, outer) || !identical(_palette, p)) {
      final t = OcTheme.of(context);
      _palette = p;
      _outer = outer;
      _look = widget.look;
      _data = p != null
          ? OcTheme.build(p, t.style, look: widget.look)
          : t.look == widget.look
          ? outer
          : outer.copyWith(extensions: [t.copyWith(look: widget.look)]);
    }
    final skin = Theme(data: _data!, child: widget.child);
    return widget.bars ? AnnotatedRegion<SystemUiOverlayStyle>(value: ocBars(dark: _data!.brightness == Brightness.dark), child: skin) : skin;
  }
}

extension OcThemeContext on BuildContext {
  /// The colours of the chosen theme.
  OcPalette get oc => OcTheme.of(this).palette;

  /// The chosen surface style.
  OcStyle get ocStyle => OcTheme.of(this).style;

  /// How conversations look.
  OcChatLook get ocLook => OcTheme.of(this).look;

  /// The phone asks for less motion: skip animations.
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;

  /// The page (or sheet) this is on is coming in right now. What is on it then stays still on it: two movements at the
  /// same time look like a fault. Only in `didChangeDependencies` or `build`.
  bool get pageComingIn {
    final r = ModalRoute.of(this);
    // (off stage: its first frame, which Flutter builds with the movement already "over")
    return r != null && (r.offstage || r.animation?.status == AnimationStatus.forward);
  }

  /// how long something may move: [d], or no time at all when the phone asks for less motion
  Duration motion(Duration d) => reduceMotion ? Duration.zero : d;
}
