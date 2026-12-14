import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';

/// What the app asks the phone for (J6).
enum OcPermission { camera, microphone, photos, notifications }

/// How a permission stands.
enum OcPermissionState {
  /// given
  granted,

  /// not asked yet, or asked and refused once: the phone will ask (show the primer first)
  ask,

  /// refused for good (or blocked by the phone's settings): only Settings can change it (the "denied" screen)
  blocked,
}

/// J6 Permissions: one place to check, ask and send people to the phone's Settings. Tests replace it.
class PermissionService {
  ph.Permission _of(OcPermission p) => switch (p) {
        OcPermission.camera => ph.Permission.camera,
        OcPermission.microphone => ph.Permission.microphone,
        OcPermission.photos => ph.Permission.photos,
        OcPermission.notifications => ph.Permission.notification,
      };

  OcPermissionState _state(ph.PermissionStatus s) => switch (s) {
        ph.PermissionStatus.granted || ph.PermissionStatus.limited || ph.PermissionStatus.provisional => OcPermissionState.granted,
        ph.PermissionStatus.permanentlyDenied || ph.PermissionStatus.restricted => OcPermissionState.blocked,
        _ => OcPermissionState.ask,
      };

  Future<OcPermissionState> status(OcPermission p) async => _state(await _of(p).status);

  /// the phone's own question; what came of it
  Future<OcPermissionState> request(OcPermission p) async => _state(await _of(p).request());

  /// the app's page in the phone's Settings
  Future<bool> openSettings() => ph.openAppSettings();
}

/// J6 the flow before using the camera, microphone, photos or notifications: given → go; not asked → the primer (then
/// the phone's question); refused for good → the denied screen with Open Settings. Returns true when it may go ahead.
class PermissionFlow {
  PermissionFlow({PermissionService? service, Future<bool?> Function(OcPermission kind, bool denied)? showPage})
      : service = service ?? locator<PermissionService>(),
        showPage = showPage ?? ((kind, denied) async => await locator<NavigationService>().navigateToPermissionView(kind: kind, denied: denied) as bool?);

  final PermissionService service;

  /// opens the J6 page for (kind, denied) and returns what it gave back
  final Future<bool?> Function(OcPermission kind, bool denied) showPage;

  /// the primer is shown once per kind and app run (after that the phone's own question is enough)
  final _primed = <OcPermission>{};

  Future<bool> ensure(OcPermission kind) async {
    switch (await service.status(kind)) {
      case OcPermissionState.granted:
        return true;
      case OcPermissionState.blocked:
        await showPage(kind, true);
        return await service.status(kind) == OcPermissionState.granted;
      case OcPermissionState.ask:
        if (_primed.add(kind)) return await showPage(kind, false) ?? false;
        return await service.request(kind) == OcPermissionState.granted;
    }
  }
}
