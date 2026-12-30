import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/theme_service.dart';
import '../../../services/wallpaper_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_palette.dart';
import '../../common/theme/oc_style.dart';

/// F5–F8 Appearance, 4 steps: theme (colours + style + night), chat theme + wallpaper, bubbles (+ text size), font.
/// Every choice applies at once and is kept on the phone.
class AppearanceViewModel extends ReactiveViewModel with OcTexts {
  AppearanceViewModel({required this.step});

  final int step;
  final theme = locator<ThemeService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [theme];

  /// day themes (Night switches to each one's night version)
  List<OcPalette> get palettes => theme.pickable.where((p) => !p.dark).toList();
  OcChatLook get look => theme.look;
  ImageProvider? get wallPicture => locator<WallpaperService>().picture(look.paper);

  /// the website's fonts go by their own names, in every language
  String fontName(OcChatFont f) => switch (f) {
        OcChatFont.club || OcChatFont.rounded || OcChatFont.system || OcChatFont.readable => t('app.font.${f.name}'),
        _ => f.family!,
      };
  String fontHint(OcChatFont f) => switch (f) {
        OcChatFont.club || OcChatFont.rounded || OcChatFont.system || OcChatFont.readable => t('app.font.${f.name}Hint'),
        _ => t('fonts.desc.${f.name}'),
      };

  /// the day version of the picked theme (the picker shows day themes; Night switches)
  String get dayId => theme.palette.dark ? (palettes.where((x) => x.nightId == theme.palette.id).firstOrNull?.id ?? theme.palette.id) : theme.palette.id;
  bool get night => theme.palette.dark;

  Future<void> pickPalette(OcPalette p) async {
    final wasNight = night;
    await theme.setPalette(p.id);
    if (wasNight && !theme.palette.dark) await theme.toggleNight();
  }

  Future<void> pickStyle(OcStyle s) => theme.setStyle(s);
  Future<void> toggleNight() => theme.toggleNight();
  Future<void> setLook(OcChatLook l) => theme.setLook(l);

  String get title => switch (step) { 1 => t('app.theme'), 2 => t('app.themeWall'), 3 => t('app.bubbles'), _ => t('app.font') };
  String get next => switch (step) { 1 => t('app.nextWallpaper'), 2 => t('app.nextBubbles'), 3 => t('app.nextFont'), _ => t('pm.done') };

  Future<void> goNext() async {
    if (step < 4) {
      // (the same screen again, one step on: allowed on purpose)
      await _nav.navigateToAppearanceView(step: step + 1, preventDuplicates: false);
    } else {
      _nav.popUntil((r) => r.settings.name == Routes.accountView || r.isFirst);
    }
  }
}
