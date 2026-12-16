import '../../../constants/oc_brand.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/config_service.dart';
import '../../../services/start_service.dart';

/// A1 Splash: everything happens in StartService.start (sign-in, configuration, stream, first screen).
class StartupViewModel extends BaseViewModel {
  final _config = locator<ConfigService>();

  /// "Connecting to the club" once texts are on the phone (not on the very first start)
  String? get connecting => _config.has('app.connecting') ? _config.t('app.connecting') : null;
  String get siteName => OcBrand.name;

  Future<void> start() => locator<StartService>().start();
}
