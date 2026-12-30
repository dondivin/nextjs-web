import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../services/app_lock_service.dart';
import '../services/theme_service.dart';
import '../ui/common/theme/oc_theme.dart';
import '../ui/views/locked/lock_gate.dart';
import 'app.locator.dart';
import 'app.router.dart';

/// The root widget: the router and the chosen theme (rebuilds when the theme or style changes).
class OcApp extends StatelessWidget {
  const OcApp({super.key});

  @override
  Widget build(BuildContext context) => ViewModelBuilder<_AppModel>.reactive(
        viewModelBuilder: _AppModel.new,
        builder: (context, m, _) => MaterialApp(
          title: 'TalkBie',
          debugShowCheckedModeBanner: false,
          theme: m.theme,
          navigatorKey: StackedService.navigatorKey,
          navigatorObservers: [StackedService.routeObserver, locator<AppLockService>().routes],
          // (a page over it can ask for its own: a chat with a theme, a photo)
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: ocBars(dark: Theme.of(context).brightness == Brightness.dark),
            child: OcLockGate(child: child ?? const SizedBox.shrink()),
          ),
          onGenerateRoute: StackedRouter().onGenerateRoute,
          initialRoute: Routes.startupView,
        ),
      );
}

class _AppModel extends ReactiveViewModel {
  final _theme = locator<ThemeService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_theme];

  ThemeData get theme => _theme.theme;
}
