import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/config_service.dart';
import '../../../services/session_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A9 House rules: the team's rules (Chat settings), read-only or to accept ([accept]: before the first post).
/// Closes with `true` once accepted.
class HouseRulesViewModel extends BaseViewModel with OcTexts {
  HouseRulesViewModel({required this.accept});

  final bool accept;
  final _nav = locator<NavigationService>();

  List<ApiHouseRule> get rules => locator<ConfigService>().config?.chat.rules ?? const [];
  String get title => ConfigService.plain(raw('rules.title'));

  Future<void> agree() async {
    try {
      await runBusyFuture(locator<SessionService>().acceptRules(), throwException: true);
      _nav.back(result: true);
    } on OcError catch (e) {
      locator<ToastService>().show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  void close() => _nav.back(result: false);
}
