import 'package:flutter/material.dart';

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

  @override
  OcTheme lerp(OcTheme? other, double t) => t < .5 || other == null ? this : other;

  /// The whole Flutter theme for one palette + style: Material widgets that slip through still use our colours.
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

extension OcThemeContext on BuildContext {
  /// The colours of the chosen theme.
  OcPalette get oc => OcTheme.of(this).palette;

  /// The chosen surface style.
  OcStyle get ocStyle => OcTheme.of(this).style;

  /// How conversations look.
  OcChatLook get ocLook => OcTheme.of(this).look;

  /// The phone asks for less motion: skip animations.
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}
