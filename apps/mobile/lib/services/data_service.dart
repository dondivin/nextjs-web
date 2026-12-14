import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import 'storage_service.dart';

/// When photos load by themselves (J11).
enum OcAutoLoad { always, wifi, never }

/// J11 Data and storage: when chat photos load by themselves (always · on Wi-Fi only · never: tap to load), the space
/// the app's temporary files take, and clearing them.
class DataService with ListenableServiceMixin {
  DataService() {
    listenToReactiveValues([_photos, _wifi]);
    _photos.value = OcAutoLoad.values.where((x) => x.name == locator<StorageService>().read(OcStorageKeys.autoPhotos)).firstOrNull ?? OcAutoLoad.always;
  }

  final _photos = ReactiveValue<OcAutoLoad>(OcAutoLoad.always);
  final _wifi = ReactiveValue<bool>(true);

  /// on Wi-Fi now (tests set it)
  set onWifi(bool v) => _wifi.value = v;
  StreamSubscription<List<ConnectivityResult>>? _sub;

  OcAutoLoad get photos => _photos.value;

  Future<void> setPhotos(OcAutoLoad v) async {
    _photos.value = v;
    await locator<StorageService>().write(OcStorageKeys.autoPhotos, v.name);
  }

  /// watch Wi-Fi vs mobile data (only needed when photos wait for Wi-Fi)
  void watch() {
    _sub ??= Connectivity().onConnectivityChanged.listen((r) => _wifi.value = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet), onError: (Object _) {});
    unawaited(Connectivity().checkConnectivity().then((r) => _wifi.value = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet)).catchError((Object _) => true));
  }

  /// a chat photo loads by itself now
  bool get autoLoadPhotos => switch (_photos.value) { OcAutoLoad.always => true, OcAutoLoad.wifi => _wifi.value, OcAutoLoad.never => false };

  /// bytes in the app's temporary folder (recordings, picked photos, downloads)
  Future<int> cacheSize() async {
    final dir = await getTemporaryDirectory();
    var n = 0;
    if (!await dir.exists()) return 0;
    await for (final f in dir.list(recursive: true, followLinks: false)) {
      if (f is File) n += await f.length().catchError((Object _) => 0);
    }
    return n;
  }

  /// empty it, and the pictures kept in memory
  Future<void> clearCache() async {
    final dir = await getTemporaryDirectory();
    if (await dir.exists()) {
      await for (final f in dir.list(followLinks: false)) {
        await f.delete(recursive: true).catchError((Object _) => f);
      }
    }
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}
