import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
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
  bool get onWifi => _wifi.value;
  StreamSubscription<List<ConnectivityResult>>? _sub;

  OcAutoLoad get photos => _photos.value;

  Future<void> setPhotos(OcAutoLoad v) async {
    _photos.value = v;
    await locator<StorageService>().write(OcStorageKeys.autoPhotos, v.name);
  }

  final _back = StreamController<void>.broadcast();
  bool _offline = false;

  /// the phone has a network again (after none): the send queue goes, the chat syncs
  Stream<void> get backOnline => _back.stream;

  final _switched = StreamController<void>.broadcast();
  Set<ConnectivityResult>? _kinds;

  /// the phone moved to another network (Wi-Fi → mobile data, or back): a call reconnects on the new one
  Stream<void> get networkChanged => _switched.stream;

  /// what the phone's network is now (from the system; tests call it themselves)
  @visibleForTesting
  void seen(List<ConnectivityResult> r) => _seen(r);

  void _seen(List<ConnectivityResult> r) {
    final kinds = r.toSet();
    if (_kinds != null && (kinds.length != _kinds!.length || !kinds.containsAll(_kinds!))) _switched.add(null);
    _kinds = kinds;
    _wifi.value = r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
    final none = r.isEmpty || r.every((x) => x == ConnectivityResult.none);
    if (_offline && !none) _back.add(null);
    _offline = none;
  }

  /// watch the network: Wi-Fi vs mobile data (photos that wait for Wi-Fi) and coming back online (sync)
  void watch() {
    _sub ??= Connectivity().onConnectivityChanged.listen(_seen, onError: (Object _) {});
    unawaited(Connectivity().checkConnectivity().then(_seen).catchError((Object _) {}));
  }

  /// a chat photo loads by itself now
  bool get autoLoadPhotos => switch (_photos.value) { OcAutoLoad.always => true, OcAutoLoad.wifi => _wifi.value, OcAutoLoad.never => false };

  /// bytes in the app's temporary folder (recordings, picked photos, downloads); [except]: paths left out (SpaceService
  /// counts them with their chat)
  Future<int> cacheSize({Set<String> except = const {}}) async {
    final dir = await getTemporaryDirectory();
    var n = 0;
    if (!await dir.exists()) return 0;
    await for (final f in dir.list(recursive: true, followLinks: false)) {
      if (f is File && !except.contains(f.path)) n += await f.length().catchError((Object _) => 0);
    }
    return n;
  }

  /// empty it but for the files of [keep], and the pictures kept in memory
  Future<void> clearCache({Set<String> keep = const {}}) async {
    final dir = await getTemporaryDirectory();
    if (await dir.exists()) {
      final kept = {for (final k in keep) File(k).parent.path};
      Future<void> empty(Directory d) async {
        for (final f in await d.list(followLinks: false).toList()) {
          if (keep.contains(f.path)) continue;
          if (f is Directory && kept.any((k) => k == f.path || k.startsWith('${f.path}/'))) {
            await empty(f);
          } else {
            await f.delete(recursive: true).catchError((Object _) => f);
          }
        }
      }

      await empty(dir);
    }
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}
