import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/start_service.dart';
import '../../common/oc_form_model.dart';

/// A2 / A2n: the server can't be reached ([offline]: no network) and no configuration is kept. Try again = start over.
class ChatUnavailableViewModel extends BaseViewModel with OcTexts {
  ChatUnavailableViewModel({required this.offline});

  final bool offline;

  Future<void> retry() => runBusyFuture(locator<StartService>().start());
}
