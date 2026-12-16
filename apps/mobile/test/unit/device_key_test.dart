import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/services/device_key_service.dart';
import 'package:oddsclub/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await locator.reset();
    final storage = StorageService();
    await storage.init();
    locator.registerSingleton<StorageService>(storage);
  });

  test('the key is made once, kept in secure storage, and its public half has the shape the server expects', () async {
    final a = DeviceKeyService();
    expect(await a.exists(), isFalse);
    final pub = await a.publicKey();
    expect(await a.exists(), isTrue);
    final raw = base64Url.decode(base64Url.normalize(pub));
    expect(raw.length, 65);
    expect(raw.first, 4);
    expect(pub.length, 87);
    expect(pub, isNot(contains('=')));
    // a second service (the app started again) finds the same key; the private half is 32 bytes of hex in the keychain
    expect(await DeviceKeyService().publicKey(), pub);
    expect(RegExp(r'^[0-9a-f]{64}$').hasMatch((await locator<StorageService>().readSecret(OcStorageKeys.deviceKey))!), isTrue);
  });

  test('a signature verifies for the same message and public key only', () async {
    final k = DeviceKeyService();
    final pub = await k.publicKey();
    final sig = await k.sign('oc-renew:v1:dev12345:1700000000000');
    expect(base64Url.decode(base64Url.normalize(sig)).length, 64);
    expect(DeviceKeyService.verify(pub, 'oc-renew:v1:dev12345:1700000000000', sig), isTrue);
    expect(DeviceKeyService.verify(pub, 'oc-renew:v1:dev12345:1700000000001', sig), isFalse);
    FlutterSecureStorage.setMockInitialValues({});
    final other = DeviceKeyService();
    expect(DeviceKeyService.verify(await other.publicKey(), 'oc-renew:v1:dev12345:1700000000000', sig), isFalse);
  });

  test('the proof carries the device and the time it signed', () async {
    final k = DeviceKeyService();
    final p = await k.proof('dev12345');
    expect((DateTime.now().millisecondsSinceEpoch - p.at).abs(), lessThan(5000));
    expect(DeviceKeyService.verify(await k.publicKey(), 'oc-renew:v1:dev12345:${p.at}', p.sig), isTrue);
  });
}
