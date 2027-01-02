import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import '../models/space.dart';
import 'storage_service.dart';

/// When a kind of file downloads by itself (J11).
enum OcAutoLoad { always, wifi, never }

/// J11 Data and storage: which files of chats download by themselves (always · on Wi-Fi only · never: on a tap), the space
/// the app's temporary files take, and clearing them.
class DataService with ListenableServiceMixin {
  DataService() {
    listenToReactiveValues([_auto, _wifi]);
    final kept = locator<StorageService>();
    _auto.value = {for (final e in _keys.entries) e.key: OcAutoLoad.values.where((x) => x.name == kept.read(e.value)).firstOrNull ?? usual[e.key]!};
  }

  /// as WhatsApp does it: photos (and GIFs) come anywhere, the big ones on Wi-Fi; voice messages always come, there is nothing to choose
  static const usual = {OcFileKind.photo: OcAutoLoad.always, OcFileKind.video: OcAutoLoad.wifi, OcFileKind.doc: OcAutoLoad.wifi};
  static const _keys = {OcFileKind.photo: OcStorageKeys.autoPhotos, OcFileKind.video: OcStorageKeys.autoVideos, OcFileKind.doc: OcStorageKeys.autoDocs};

  final _auto = ReactiveValue<Map<OcFileKind, OcAutoLoad>>(usual);
  final _wifi = ReactiveValue<bool>(true);

  /// on Wi-Fi now (tests set it)
  set onWifi(bool v) => _wifi.value = v;
  bool get onWifi => _wifi.value;
  StreamSubscription<List<ConnectivityResult>>? _sub;

  OcAutoLoad autoOf(OcFileKind k) => _auto.value[k] ?? OcAutoLoad.always;

  Future<void> setAuto(OcFileKind k, OcAutoLoad v) async {
    _auto.value = {..._auto.value, k: v};
    await locator<StorageService>().write(_keys[k]!, v.name);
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

  /// watch the network: Wi-Fi vs mobile data (files that wait for Wi-Fi) and coming back online (sync)
  void watch() {
    _sub ??= Connectivity().onConnectivityChanged.listen(_seen, onError: (Object _) {});
    unawaited(Connectivity().checkConnectivity().then(_seen).catchError((Object _) {}));
  }

  /// a file of this kind downloads by itself now
  bool loads(OcFileKind k) => switch (autoOf(k)) { OcAutoLoad.always => true, OcAutoLoad.wifi => _wifi.value, OcAutoLoad.never => false };

  /// bytes in the app's temporary folder (recordings, picked photos, pictures of people)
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
      for (final f in await dir.list(followLinks: false).toList()) {
        await f.delete(recursive: true).catchError((Object _) => f);
      }
    }
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}
