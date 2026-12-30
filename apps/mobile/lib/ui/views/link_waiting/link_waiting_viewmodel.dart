import 'dart:async';

import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/devices_service.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/live_service.dart';
import '../../../services/session_service.dart';
import '../../../services/start_service.dart';
import '../../common/oc_form_model.dart';

/// On the new device: the code to compare, until the main phone approves; then until its chats are here.
class LinkWaitingViewModel extends ReactiveViewModel with OcTexts {
  final _devices = locator<DevicesService>();
  final _e2ee = locator<E2eeService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_devices, locator<LiveService>()];

  bool get bringing => _devices.linking == OcLinking.bringing;

  List<String> groups = const [];
  bool codeFailed = false;
  bool _making = false, _left = false;
  Timer? _again;

  void init() {
    _devices.addListener(_onChange);
    unawaited(_code());
    _onChange();
  }

  Future<void> _code() async {
    if (_making || groups.isNotEmpty || bringing) return;
    _making = true;
    try {
      await _e2ee.ready;
      final code = await _e2ee.linkCode();
      groups = code?.split(' ') ?? const [];
      codeFailed = false;
    } catch (_) {
      codeFailed = true;   // (no internet: tried again below)
    } finally {
      _making = false;
    }
    if (disposed) return;
    if (groups.isEmpty) _again = Timer(const Duration(seconds: 3), () => unawaited(_code()));
    rebuildUi();
  }

  void _onChange() {
    if (_devices.linking != OcLinking.no) return unawaited(_code());
    if (!locator<SessionService>().signedIn) return;   // (signed out from the main phone: the start page comes)
    unawaited(open());
  }

  /// the chats are here, or later is fine
  Future<void> open() async {
    if (_left) return;
    _left = true;
    _devices.brought();
    await locator<StartService>().home();
  }

  Future<void> signOut() async {
    if (_left) return;
    _left = true;
    await runBusyFuture(locator<SessionService>().signOut());
    await locator<StartService>().signedOut();
  }

  @override
  void dispose() {
    _again?.cancel();
    _devices.removeListener(_onChange);
    super.dispose();
  }
}
