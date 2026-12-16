import 'dart:io';

import 'package:uuid/uuid.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import 'api/generated/api_models.g.dart';
import 'device_key_service.dart';
import 'start_service.dart';
import 'storage_service.dart';

/// This phone as the server knows it (code sign-in, one device per account, docs/CHAT-MOBILE-API.md §8.11): an id
/// made once when the app is installed and kept in secure storage, a name, the platform and the app's version.
class DeviceService {
  final _storage = locator<StorageService>();
  String? _id;

  /// the platform (tests set it)
  static ApiDevicePlatform platform = Platform.isIOS ? ApiDevicePlatform.ios : ApiDevicePlatform.android;

  /// what the other phone shows ("iPhone", "Android phone"); a model name needs a device-info package
  String get name => platform == ApiDevicePlatform.ios ? 'iPhone' : 'Android phone';

  Future<String> id() async {
    final had = _id ?? await _storage.readSecret(OcStorageKeys.device);
    if (had != null) return _id = had;
    final made = const Uuid().v4();
    await _storage.writeSecret(OcStorageKeys.device, made);
    return _id = made;
  }

  /// the `device` of `auth-start`
  /// (with the public key of this phone: the server keeps it for `session-renew`)
  Future<ApiDeviceInput> describe() async =>
      ApiDeviceInput(id: await id(), name: name, platform: platform, app: await StartService.appVersion(), key: await locator<DeviceKeyService>().publicKey());
}
