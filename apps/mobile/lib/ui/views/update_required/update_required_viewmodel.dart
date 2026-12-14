import 'dart:io' show Platform;

import 'package:stacked/stacked.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app.locator.dart';
import '../../../services/config_service.dart';
import '../../common/oc_form_model.dart';

/// J12 Update needed: this version is older than the server allows; the button opens the store.
class UpdateRequiredViewModel extends BaseViewModel with OcTexts {
  UpdateRequiredViewModel({required this.current});

  /// this app's version
  final String current;

  String? get storeUrl {
    final a = locator<ConfigService>().config?.app;
    return Platform.isIOS ? a?.ios : a?.android;
  }

  String get versionLine => t('app.update.version', {'current': current, 'min': locator<ConfigService>().config?.app?.minVersion ?? ''});

  Future<void> update() async {
    final u = storeUrl;
    if (u != null) await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
  }
}
