import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import '../ui/common/theme/oc_chat_look.dart';
import '../ui/common/theme/oc_palette.dart';
import '../ui/common/theme/oc_palettes.g.dart';
import '../ui/common/theme/oc_style.dart';
import '../ui/common/theme/oc_theme.dart';
import 'config_service.dart';
import 'storage_service.dart';

/// The look the person picked (F5 Appearance): a colour theme (with its night version) and a surface style.
/// Saved on the phone. The whole app rebuilds from [theme] when it changes.
class ThemeService with ListenableServiceMixin {
  ThemeService() {
    listenToReactiveValues([_paletteId, _style, _look]);
    try {
      final raw = _storage.read(OcStorageKeys.look);
      if (raw != null) _look.value = OcChatLook.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {}
    _paletteId.value = _valid(_storage.read(OcStorageKeys.palette)) ?? ocDefaultPalette;
    _style.value = OcStyle.fromId(_storage.read(OcStorageKeys.style) ?? ocDefaultStyle);
    _config.addListener(_teamColours);
    _teamColours();
  }

  final _config = locator<ConfigService>();
  String? _team;

  /// the Navy chat theme follows the back office (Chat theme page)
  void _teamColours() {
    final theme = _config.config?.theme, now = theme == null ? null : jsonEncode(theme);
    if (now == _team) return;
    _team = now;
    OcChatTheme.team = theme == null ? null : OcChatTheme.fromServer(theme);
    notifyListeners();
  }

  final _storage = locator<StorageService>();
  final _paletteId = ReactiveValue<String>(ocDefaultPalette);
  final _style = ReactiveValue<OcStyle>(OcStyle.flat);
  final _look = ReactiveValue<OcChatLook>(const OcChatLook());

  OcChatLook get look => _look.value;

  Future<void> setLook(OcChatLook look) async {
    _look.value = look;
    await _storage.write(OcStorageKeys.look, jsonEncode(look.toJson()));
  }

  OcPalette get palette => ocPalettes[_paletteId.value]!;
  OcStyle get style => _style.value;
  ThemeData get theme => OcTheme.build(palette, style, look: look);

  /// the themes of the picker, in the design's order
  List<OcPalette> get pickable => [for (final id in ocPickerOrder) ocPalettes[id]!];

  /// every theme, night versions included (the gallery shows them all)
  List<OcPalette> get all => ocPalettes.values.toList();

  Future<void> setPalette(String id) async {
    if (_valid(id) == null) return;
    _paletteId.value = id;
    await _storage.write(OcStorageKeys.palette, id);
  }

  Future<void> setStyle(OcStyle style) async {
    _style.value = style;
    await _storage.write(OcStorageKeys.style, style.id);
  }

  /// switch between a theme and its night version
  Future<void> toggleNight() async {
    final p = palette;
    if (!p.dark && p.nightId != null) return setPalette(p.nightId!);
    if (p.dark) {
      final day = ocPalettes.values.where((d) => !d.dark && d.nightId == p.id).firstOrNull;
      if (day != null) return setPalette(day.id);
    }
  }

  static String? _valid(String? kept) {
    final id = kept == 'oddsclub' ? 'claret' : kept;   // (its name in the app up to 1.0.3)
    return id != null && ocPalettes.containsKey(id) ? id : null;
  }
}
