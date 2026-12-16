import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/config_service.dart';
import '../../common/oc_form_model.dart';

/// A9 Terms and agreements: the team's text (Chat settings, in the back office), read-only. New members tick that
/// they agree on the sign-up screen (it links here); there is no other gate.
class TermsViewModel extends BaseViewModel with OcTexts {
  final _nav = locator<NavigationService>();

  List<ApiHouseRule> get items => locator<ConfigService>().config?.chat.rules ?? const [];
  String get title => ConfigService.plain(raw('terms.title'));

  void close() => _nav.back();
}
