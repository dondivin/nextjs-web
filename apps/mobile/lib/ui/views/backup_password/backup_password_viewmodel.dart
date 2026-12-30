import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/backup_service.dart';
import '../../common/oc_form_model.dart';

/// The backup password (twice): turns the backup on, or changes it. The first backup is made at once.
class BackupPasswordViewModel extends OcFormModel {
  final _backup = locator<BackupService>();

  /// changing it (it was on when the screen opened)
  late final bool change = _backup.on;

  @override
  bool check() {
    final pw = value('password');
    final long = keep('password', pw.length < 8 ? 'auth.err.password' : null);
    return keep('repeat', value('repeat') != pw ? 'app.twoStep.err.repeat' : null) && long;
  }

  Future<void> save() async {
    if (await submit(() => _backup.setPassword(value('password')))) locator<NavigationService>().back();
  }
}
