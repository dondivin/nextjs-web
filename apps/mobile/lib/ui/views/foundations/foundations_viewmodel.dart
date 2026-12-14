import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../services/live_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../../services/theme_service.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../common/theme/oc_palette.dart';
import '../../common/theme/oc_style.dart';

/// The foundations gallery (developers only): every shared widget in every theme, night version and style, to check
/// them against design/mobile/screens/ before building a screen. Not a screen of the app.
class FoundationsViewModel extends ReactiveViewModel {
  final _theme = locator<ThemeService>();
  final _live = locator<LiveService>();
  final _session = locator<SessionService>();
  final _dialogs = locator<DialogService>();
  final _menus = locator<MenuService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_theme, _live, _session];

  OcPalette get palette => _theme.palette;
  OcStyle get style => _theme.style;
  List<OcPalette> get palettes => _theme.all;
  String get liveState => _live.state.name;
  String get who => _session.signedIn ? (_session.name ?? '') : 'guest';

  bool get signedIn => _session.signedIn;

  /// until the chat list exists this gallery is home: sign out here (or go to the start screens as a guest)
  Future<void> leave() async {
    if (_session.signedIn) await runBusyFuture(_session.signOut());
    await locator<StartService>().signedOut();
  }

  void setPalette(OcPalette p) => _theme.setPalette(p.id);
  void setStyle(OcStyle s) => _theme.setStyle(s);
  void toggleNight() => _theme.toggleNight();

  int dock = 0;
  void setDock(int i) {
    dock = i;
    rebuildUi();
  }

  String filter = 'All';
  void setFilter(String f) {
    filter = f;
    rebuildUi();
  }

  bool muted = true;
  void setMuted(bool v) {
    muted = v;
    rebuildUi();
  }

  /// shows the button's spinner for two seconds (Stacked's busy flag)
  Future<void> pressBusy() => runBusyFuture(Future<void>.delayed(const Duration(seconds: 2)));

  String last = '';

  Future<void> confirm() async {
    final r = await _dialogs.showCustomDialog(
      variant: DialogType.confirm,
      title: 'Leave Derby Day?',
      description: 'You will stop getting its messages.',
      mainButtonTitle: 'Leave',
      secondaryButtonTitle: 'Cancel',
      data: true,
    );
    last = 'confirm → ${r?.confirmed}';
    rebuildUi();
  }

  Future<void> options() async {
    final r = await _menus.show(
      title: 'Message',
      actions: const [
        OcMenuAction(id: 'reply', label: 'Reply', icon: Icons.reply_rounded),
        OcMenuAction(id: 'copy', label: 'Copy', icon: Icons.copy_rounded),
        OcMenuAction(id: 'delete', label: 'Delete', icon: Icons.delete_outline_rounded, danger: true),
      ],
    );
    last = 'options → $r';
    rebuildUi();
  }
}
