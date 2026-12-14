import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../services/config_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/start_service.dart';
import '../../../services/toast_service.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A3 Welcome: create an account, sign in, or look around as a guest; pick the language.
class WelcomeViewModel extends ReactiveViewModel with OcTexts {
  final _config = locator<ConfigService>();
  final _nav = locator<NavigationService>();
  final _menus = locator<MenuService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_config];

  String get siteName => _config.config?.siteName ?? 'OddsClub';

  /// the language now, in its own words ("Français")
  String get language {
    final c = _config.config;
    return c?.languages.where((l) => l.code == c.locale).firstOrNull?.nativeName ?? _config.locale.toUpperCase();
  }

  bool get manyLanguages => (_config.config?.languages.length ?? 0) > 1;

  void signUp() => _nav.navigateToSignUpView();
  void signIn() => _nav.navigateToSignInView();
  Future<void> asGuest() => locator<StartService>().asGuest();

  Future<void> pickLanguage() async {
    final langs = _config.config?.languages ?? const [];
    final code = await _menus.show(
      title: t('app.language'),
      closeLabel: t('md.close'),
      actions: [for (final l in langs) OcMenuAction(id: l.code, label: l.nativeName, icon: l.code == _config.locale ? Icons.check_rounded : null)],
    );
    if (code == null || code == _config.locale) return;
    await runBusyFuture(_config.load(locale: code).then<void>((_) {}).catchError((Object e) {
      locator<ToastService>().show(t('auth.err.generic'), kind: OcToastKind.bad);
    }));
  }
}
