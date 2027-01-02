import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../constants/oc_storage_keys.dart';
import 'call_service.dart';
import 'config_service.dart';
import 'logger_service.dart';
import 'phone_lock.dart';
import 'session_service.dart';
import 'storage_service.dart';
import 'page_note_service.dart';

/// How long the app may be away before it locks.
enum OcLockAfter {
  now(0),
  minute(1),
  quarter(15),
  hour(60);

  const OcLockAfter(this.minutes);
  final int minutes;
  Duration get time => Duration(minutes: minutes);
}

/// App lock: TalkBie opens with Face ID, a fingerprint or the phone's passcode. On this phone only (kept in the
/// keychain / keystore, so installing the app again does not turn it off). The lock page lies over every screen
/// (`OcLockGate`); what comes meanwhile (messages, a tapped notification) waits under it, and a call can be answered.
class AppLockService with ListenableServiceMixin, WidgetsBindingObserver {
  AppLockService() {
    listenToReactiveValues([_after, _locked, _away]);
  }

  final _storage = locator<StorageService>();
  final _phone = locator<PhoneLockService>();

  final _after = ReactiveValue<OcLockAfter?>(null);
  final _locked = ReactiveValue<bool>(false);
  final _away = ReactiveValue<bool>(false);

  /// iPhone takes its app-switcher picture after `inactive`: a plain page is shown from then on. (Android: MainActivity.)
  @visibleForTesting
  static bool coverWhenInactive = Platform.isIOS;

  /// a picker of ours (photos, camera, files) may stay open this long, whatever the setting
  static const pickerTime = Duration(minutes: 2);

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  bool get on => _after.value != null;
  OcLockAfter get after => _after.value ?? OcLockAfter.now;

  bool get _inCall => locator<CallService>().busy && (routes.top == Routes.callView || routes.top == Routes.groupCallView);

  /// the lock page is on screen
  bool get visible => on && _locked.value && locator<SessionService>().signedIn && !_inCall;

  /// the plain page for the app switcher
  bool get covered => on && _away.value && !_asking && locator<SessionService>().signedIn && !_inCall;

  /// which page is on top (a call screen is let through)
  late final routes = OcTopRoute(notifyListeners);

  /// Before the first frame: a new start is always locked. Watching starts here, ahead of the app's own back button.
  Future<void> restore() async {
    WidgetsBinding.instance.addObserver(this);
    await _read();
  }

  bool _unread = false;

  /// The setting couldn't be read when the app started: again, before anything of the account shows. Throws when it still can't.
  Future<void> known() async {
    if (_unread) await _read(must: true);
  }

  Future<void> _read({bool must = false}) async {
    try {
      final kept = int.tryParse(await _storage.readSecret(OcStorageKeys.appLock) ?? '');
      _unread = false;
      if (kept == null) return;
      _after.value = OcLockAfter.values.firstWhere((a) => a.minutes == kept, orElse: () => OcLockAfter.now);
      _lock();
      unawaited(_phone.hideInRecents(true));
    } catch (e, s) {
      _unread = true;
      locator<LoggerService>().error('app lock: the setting could not be read', e, s);
      if (must) rethrow;
    }
  }

  /// The app was started without its screen (a reply from a notification): the phone is asked when it is opened.
  void startedOffScreen() => _state = AppLifecycleState.paused;

  // ---- the setting ----
  /// The phone's check first: only its owner turns it on, or off.
  Future<OcUnlock> turnOn() async {
    final r = await _ask();
    if (r == OcUnlock.yes) await setAfter(OcLockAfter.now);
    return r;
  }

  Future<OcUnlock> turnOff() async {
    final r = await _ask();
    if (r != OcUnlock.no) await clear();
    return r;
  }

  Future<void> setAfter(OcLockAfter a) async {
    _after.value = a;
    unawaited(_phone.hideInRecents(true));
    await _storage.writeSecret(OcStorageKeys.appLock, '${a.minutes}');
  }

  /// off (also when the account signs out)
  Future<void> clear() async {
    _after.value = null;
    _locked.value = false;
    _leftAt = null;
    unawaited(_phone.hideInRecents(false));
    await _storage.writeSecret(OcStorageKeys.appLock, null);
  }

  // ---- unlocking ----
  bool _asking = false, _askedAlone = false;

  Future<OcUnlock> _ask() async {
    if (_asking) return OcUnlock.no;
    _asking = true;
    try {
      final t = locator<ConfigService>().t;
      return await _phone.ask(title: t('app.lock.reason'), reason: t('app.lock.how'), cancel: t('search.cancel'));
    } finally {
      _asking = false;
    }
  }

  /// the Unlock button, and by itself once each time the page comes up ([unlockAlone])
  Future<void> unlock() async {
    if (!_locked.value) return;
    switch (await _ask()) {
      case OcUnlock.yes:
        _leftAt = null;
        _locked.value = false;
      case OcUnlock.no:
        break;
      case OcUnlock.noPhoneLock:
        // the phone's lock was removed since (only its owner can): nothing to ask with, so nobody is shut out
        await clear();
        locator<PageNoteService>().say(locator<ConfigService>().t('app.lock.gone'), problem: false);
    }
  }

  Future<void> unlockAlone() async {
    if (!visible || _asking || _askedAlone || !_here) return;
    _askedAlone = true;
    await unlock();
  }

  void _lock() {
    if (_locked.value) return;
    _askedAlone = false;
    _locked.value = true;
  }

  // ---- leaving and coming back ----
  DateTime? _leftAt;
  AppLifecycleState? _state;

  /// the app is in front
  bool get _here => switch (_state ?? WidgetsBinding.instance.lifecycleState) { null || AppLifecycleState.resumed => true, _ => false };

  int _pickers = 0, _pickersDone = 0;

  /// Runs [work] that opens a page of the phone (photos, camera, files): choosing a photo does not lock the app.
  Future<T> picking<T>(Future<T> Function() work) async {
    _pickers++;
    try {
      return await work();
    } finally {
      // (Android hands the photo over just before the app is back: still counted until then)
      if (_here) {
        _pickers--;
      } else {
        _pickersDone++;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final from = _state;
    _state = state;
    switch (state) {
      case AppLifecycleState.inactive:
        if (coverWhenInactive) _away.value = true;
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        // (`hidden` also comes on the way back, after `paused`: that is not leaving. The phone's passcode page on Android
        // sends the app away and back like this, with its answer in between.)
        if (!on || from == AppLifecycleState.paused) return;
        if (_leftAt == null && !_asking) _askedAlone = false;
        _leftAt ??= clock();
        if (after == OcLockAfter.now && _pickers == 0 && !_asking) _lock();
      case AppLifecycleState.resumed:
        final left = _leftAt;
        _leftAt = null;
        if (on && left != null) {
          final away = clock().difference(left);
          final limit = _pickers > 0 && after.time < pickerTime ? pickerTime : after.time;
          if (away.isNegative || away >= limit) _lock();   // (negative: the phone's clock was put back)
        }
        _pickers -= _pickersDone;
        _pickersDone = 0;
        _away.value = false;
        unawaited(unlockAlone());
      case AppLifecycleState.detached:
        break;
    }
  }

  /// Android's back button on the lock page leaves the app; it must not move the screens under it.
  @override
  Future<bool> didPopRoute() async {
    if (!visible) return false;
    await SystemNavigator.pop();
    return true;
  }
}

/// The name of the page on top (menus and dialogs over it don't count).
class OcTopRoute extends NavigatorObserver {
  OcTopRoute(this._changed);

  final void Function() _changed;
  final _pages = <Route<dynamic>>[];

  String? get top => _pages.isEmpty ? null : _pages.last.settings.name;

  // (told while the screens are being built: the listeners hear it right after)
  void _tell() => scheduleMicrotask(_changed);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    _pages.add(route);
    _tell();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);

  void _gone(Route<dynamic> route) {
    if (_pages.remove(route)) _tell();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = oldRoute == null ? -1 : _pages.indexOf(oldRoute);
    if (at >= 0) _pages.removeAt(at);
    if (newRoute is PageRoute) _pages.insert(at >= 0 ? at : _pages.length, newRoute);
    _tell();
  }
}
