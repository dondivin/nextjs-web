import 'dart:async';

import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/devices_service.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/toast_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// On the main phone: a device wants to be used beside it. Its code is compared, then it is approved or signed out.
class LinkApproveViewModel extends ReactiveViewModel with OcTexts {
  LinkApproveViewModel({required this.id});
  final String id;

  final _devices = locator<DevicesService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_devices];

  /// the device whose code is shown, with the identity the code was made from: that one is approved, no other
  ApiOtherDevice? device;
  List<String> groups = const [];
  String? problem;

  /// approve / refuse on its way
  bool? answering;
  bool _loading = false, _done = false;

  String get name => device?.name ?? '';

  void init() {
    _devices.addListener(_onChange);
    unawaited(load());
  }

  void _onChange() {
    if (groups.isEmpty) unawaited(load());   // (its keys are there now)
  }

  Future<void> load() async {
    if (_loading || _done) return;
    _loading = true;
    problem = null;
    try {
      await _devices.load();
      final d = _devices.others.where((x) => x.id == id).firstOrNull;
      if (d == null || !d.waiting) return _close();
      final code = await locator<E2eeService>().linkCode(n: d.n, identityKey: d.identityKey);
      device = d;
      groups = code?.split(' ') ?? const [];
    } on OcError catch (e) {
      problem = _words(e);
    } catch (_) {
      problem = t('auth.err.generic');
    } finally {
      _loading = false;
    }
    if (!disposed) rebuildUi();
  }

  String _words(OcError e) => e.offline ? t('chat.offline') : (e.message ?? t('auth.err.generic'));

  Future<void> approve() => _answer(true, () => _devices.approve(device!), 'app.devices.approved', OcToastKind.ok);
  Future<void> refuse() => _answer(false, () => _devices.remove(id), 'app.devices.refused', OcToastKind.info);

  Future<void> _answer(bool yes, Future<void> Function() work, String said, OcToastKind kind) async {
    if (answering != null || (yes && groups.isEmpty)) return;
    answering = yes;
    rebuildUi();
    try {
      await work();
      locator<ToastService>().show(t(said, {'device': name}), kind: kind);
      return _close();
    } on OcError catch (e) {
      // (its keys changed meanwhile: another code to compare)
      if (e.status == 409) {
        groups = const [];
        unawaited(load());
      }
      locator<ToastService>().show(_words(e), kind: OcToastKind.bad);
    } catch (_) {
      locator<ToastService>().show(t('auth.err.generic'), kind: OcToastKind.bad);
    }
    answering = null;
    if (!disposed) rebuildUi();
  }

  void close() => _close();

  void _close() {
    if (_done) return;
    _done = true;
    _nav.back();
  }

  @override
  void dispose() {
    _devices.removeListener(_onChange);
    super.dispose();
  }
}
