import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/backup_service.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// Settings → Chat backup: on (the last one, back up now, by itself, password, delete), off with a backup on the
/// server (restore it, or start again), or off with none (what it is for, turn it on).
class BackupViewModel extends ReactiveViewModel with OcTexts {
  final backup = locator<BackupService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [backup];

  /// this device is linked to the main phone, which makes the backup for all
  bool get linked => locator<E2eeService>().linked;

  bool loaded = false;

  /// the error of the last load (null: none)
  String? loadError;

  Future<void> load() async {
    loadError = null;
    rebuildUi();
    try {
      await backup.load();
      loaded = true;
    } catch (e) {
      loadError = _words(e);
      loaded = backup.on;   // (offline: what this phone knows still shows)
    }
    rebuildUi();
  }

  ApiBackupInfoResultBackup? get remote => backup.remote;

  String _day(DateTime d) => '${OcFormat.day(d, backup.now(), today: t('time.today'), yesterday: t('time.yesterday'))} ${OcFormat.time(d)}';

  // ---- on ----
  String get last => backup.at == null ? t('app.backup.never') : _day(backup.at!);
  String get size => OcFormat.size(backup.size);
  String get messages => OcFormat.count(backup.messages);

  // ---- off, one on the server ----
  String get remoteAt => _day(DateTime.fromMillisecondsSinceEpoch(remote!.at));
  String get remoteSize => OcFormat.size(remote!.size);
  String get remoteMessages => OcFormat.count(BackupService.messagesIn(remote!));

  Future<void> backUpNow() => _do(backup.backUp);
  Future<void> setAuto(bool on) => backup.setAuto(on);
  void password() => _nav.navigateToBackupPasswordView();
  void restore() => _nav.navigateToRestoreBackupView(start: false);

  /// a new backup replaces the one on the server: what is only in it is lost
  Future<void> startAgain() async {
    if (await _sure('app.backup.replaceConfirm', 'app.backup.replaceText', 'app.backup.newBackup')) password();
  }

  Future<void> delete() async {
    if (await _sure('app.backup.deleteConfirm', 'app.backup.deleteText', 'app.backup.delete')) await _do(backup.delete);
  }

  Future<bool> _sure(String title, String text, String action) async {
    final r = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: t(title),
      description: t(text),
      mainButtonTitle: t(action),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    return r?.confirmed == true;
  }

  Future<void> _do(Future<void> Function() work) async {
    try {
      await work();
    } catch (e) {
      locator<ToastService>().show(_words(e), kind: OcToastKind.bad);
    }
  }

  String _words(Object e) => e is OcError && e.offline ? t('chat.offline') : (e is OcError ? e.message : null) ?? t('auth.err.generic');
}
