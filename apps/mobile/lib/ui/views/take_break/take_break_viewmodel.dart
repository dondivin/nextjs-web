import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/break_service.dart';
import '../../../services/start_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

/// I7 Take a break: how long, then start (back to the chat list, which shows the break).
class TakeBreakViewModel extends BaseViewModel with OcTexts {
  final _break = locator<BreakService>();

  OcBreakLength length = OcBreakLength.tonight;

  List<OcBreakLength> get lengths => OcBreakLength.values;

  String label(OcBreakLength l) => t('app.break.${l.name}');

  void pick(OcBreakLength l) {
    length = l;
    notifyListeners();
  }

  /// "Start break until 08:00"
  String get startLabel => t('app.breakStart', {'time': OcFormat.until(BreakService.end(length), BreakService.now())});

  Future<void> start() async {
    await _break.start(length);
    await locator<StartService>().home();
  }
}
