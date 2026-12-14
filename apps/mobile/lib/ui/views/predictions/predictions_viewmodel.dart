import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/match_service.dart';
import '../../common/oc_form_model.dart';

/// I2 My predictions: my run of right answers, my points, how often I'm right, and the last 20.
class PredictionsViewModel extends BaseViewModel with OcTexts {
  ApiPredictionRecord? record;
  bool failed = false;

  Future<void> load() async {
    failed = false;
    await runBusyFuture(() async {
      try {
        record = await locator<MatchService>().myRecord();
      } on OcError {
        failed = true;
      }
    }());
  }

  int get streak => record?.streak ?? 0;

  /// "Your best is 9. Two more to beat it." / "Your best run yet."
  String get streakLine {
    final r = record;
    if (r == null) return '';
    if (r.best <= r.streak) return r.streak == 0 ? t('app.streakStart') : t('app.streakBest');
    return t('app.streakToBeat', {'best': r.best, 'n': r.best - r.streak + 1});
  }

  String get rightPct => (record?.settled ?? 0) == 0 ? '–' : '${(100 * record!.right / record!.settled).round()}%';
  String get points => '${record?.points ?? 0}';
  String get best => '${record?.best ?? 0}';

  List<ApiPredictionRecordRecentItem> get recent => record?.recent ?? const [];

  /// "Winner: Harbour City"
  String pickLine(ApiPredictionRecordRecentItem x) => t('app.pickLine', {
        'pick': switch (x.pick) { ApiPredictionMatchMine.home => x.home, ApiPredictionMatchMine.away => x.away, _ => t('app.oddDraw') },
      });

  /// "Right +10" · "Waiting" · "Wrong"
  String resultLabel(ApiPredictionRecordRecentItem x) => switch (x.result) {
        ApiPredictionMatchResult.right => t('app.resultRight', {'n': x.points}),
        ApiPredictionMatchResult.wrong => t('app.resultWrong'),
        ApiPredictionMatchResult.voidValue => t('app.resultVoid'),
        _ => t('app.resultWaiting'),
      };
}
