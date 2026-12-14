import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/permission_service.dart';
import '../../common/oc_form_model.dart';

/// J6 Permission primer (before the phone asks) and denied (only Settings can change it). Returns true when given.
class PermissionViewModel extends BaseViewModel with OcTexts {
  PermissionViewModel({required this.kind, required this.denied});

  final OcPermission kind;
  final bool denied;
  final _perm = locator<PermissionService>();

  /// app.perm.(kind).title / .body / .points (primer) / .offTitle / .offBody (denied)
  String text(String part) => t('app.perm.${kind.name}.$part');

  /// the primer's three lines
  List<String> get points => text('points').split('|').where((x) => x.trim().isNotEmpty).toList();

  Future<void> allow() async {
    final s = await runBusyFuture(_perm.request(kind));
    locator<NavigationService>().back(result: s == OcPermissionState.granted);
  }

  Future<void> openSettings() async {
    await _perm.openSettings();
    locator<NavigationService>().back(result: false);
  }

  void notNow() => locator<NavigationService>().back(result: false);
}
