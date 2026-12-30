import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/backup_service.dart';
import '../../../services/start_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';

/// Restore the backup with its password: after signing in on a phone without the chats ([start]: it can be skipped,
/// then home), or from Settings → Chat backup (then back there).
class RestoreBackupViewModel extends OcFormModel {
  RestoreBackupViewModel({required this.start});

  final bool start;
  final _backup = locator<BackupService>();

  /// how many messages came back (null: not yet)
  int? restored;

  String get about {
    final b = _backup.remote;
    if (b == null) return '';
    final at = DateTime.fromMillisecondsSinceEpoch(b.at);
    final day = OcFormat.day(at, _backup.now(), today: t('time.today'), yesterday: t('time.yesterday'));
    return t('app.backup.about', {'date': '$day ${OcFormat.time(at)}', 'n': OcFormat.count(BackupService.messagesIn(b))});
  }

  String get doneText => t('app.backup.doneText', {'n': OcFormat.count(restored ?? 0)});

  /// a wrong password shows under the field; anything else in the line of the page
  @override
  Map<String, List<String>> get serverErrors => const {'password': ['app.backup.err.password']};

  @override
  bool check() => keep('password', value('password').isEmpty ? 'app.backup.err.password' : null);

  Future<void> restore() => submit(() async => restored = await _backup.restore(value('password')));

  /// skip, or done
  Future<void> leave() async {
    if (start) return locator<StartService>().home();
    locator<NavigationService>().back();
  }
}
