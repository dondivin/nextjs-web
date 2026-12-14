import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../services/theme_service.dart';
import 'app.locator.dart';
import 'app.router.dart';

/// The root widget: the router and the chosen theme (rebuilds when the theme or style changes).
class OcApp extends StatelessWidget {
  const OcApp({super.key});

  @override
  Widget build(BuildContext context) => ViewModelBuilder<_AppModel>.reactive(
        viewModelBuilder: _AppModel.new,
        builder: (context, m, _) => MaterialApp(
          title: 'OddsClub',
          debugShowCheckedModeBanner: false,
          theme: m.theme,
          navigatorKey: StackedService.navigatorKey,
          navigatorObservers: [StackedService.routeObserver],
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
