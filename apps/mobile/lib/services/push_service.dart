import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';

import '../app/app.locator.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'call_service.dart';
import 'config_service.dart';
import 'logger_service.dart';
import 'notice_service.dart';
import 'oc_ring.dart';

/// Notifications on this phone, and ringing for calls when the app is closed.
///
/// - Registers the phone with the server (`push-subscribe`): an Android phone with its Firebase token, an iPhone with
///   its Apple token plus its PushKit (VoIP) token, so a call rings through CallKit even when the app is closed.
/// - Android: a call push wakes the app in the background ([ocPushInBackground]) and shows the full-screen ring.
///   iPhone: the VoIP push is handled natively (AppDelegate) and rings through CallKit.
/// - Answer / Decline / Hang up on the phone's own call screen reach [CallService].
///
/// Does nothing when the phone has no Firebase files (google-services.json / GoogleService-Info.plist) or the server
/// sends no phone push: the app still rings while it is open (the live stream).
class PushService with WidgetsBindingObserver {
  /// off in widget tests (no phone plugins there)
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  final _log = locator<LoggerService>();
  OcApi get _api => locator<ApiService>().api;
  CallService get _calls => locator<CallService>();

  bool _on = false;
  ({ApiPushInfoNativeItem kind, String token})? _mine;
  StreamSubscription<Object?>? _ringSub, _tokenSub, _msgSub;
  AppLifecycleState _state = AppLifecycleState.resumed;

  /// Signed in: follow the phone's ring events, pick up a call answered while the app was closed, register for push.
  Future<void> attach() async {
    if (_on || !enabled) return;
    _on = true;
    unawaited(locator<NoticeService>().words());
    locator<ConfigService>().addListener(_words);   // (another language)
    WidgetsBinding.instance.addObserver(this);
    _ringSub = FlutterCallkitIncoming.onEvent.listen((e) => unawaited(_onRing(e)), onError: (_) {});
    unawaited(_pickUp());
    await _register();
  }

  void _words() => unawaited(locator<NoticeService>().words());

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _state = state;

  Future<void> _register() async {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      _log.info('push: not set up on this phone (no Firebase files): $e');
      return;
    }
    try {
      final fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(ocPushInBackground);
      _msgSub = FirebaseMessaging.onMessage.listen(_whileOpen);
      await fm.requestPermission();
      await _send();
      // the registration token, which the server sends to (FCM HTTP v1 `token`); the newer register()/onRegistered gives
      // an installation id the server doesn't send to yet
      // ignore: deprecated_member_use
      _tokenSub = fm.onTokenRefresh.listen((_) => unawaited(_send()));
    } catch (e, s) {
      _log.error('push: registering failed', e, s);
    }
  }

  /// Give the server this phone's tokens (again when one changes).
  Future<void> _send() async {
    final kinds = locator<ConfigService>().config?.push.native ?? const <ApiPushInfoNativeItem>[];
    final fm = FirebaseMessaging.instance;
    try {
      ApiPushInfoNativeItem kind;
      String? token, voip;
      if (Platform.isIOS && kinds.contains(ApiPushInfoNativeItem.apns)) {
        kind = ApiPushInfoNativeItem.apns;
        // Apple's token can take a moment after the permission
        for (var i = 0; i < 5 && token == null; i++) {
          token = await fm.getAPNSToken();
          if (token == null) await Future<void>.delayed(const Duration(seconds: 2));
        }
        voip = await FlutterCallkitIncoming.getDevicePushTokenVoIP();
      } else if (kinds.contains(ApiPushInfoNativeItem.fcm)) {
        kind = ApiPushInfoNativeItem.fcm;
        // ignore: deprecated_member_use
        token = await fm.getToken();
      } else {
        _log.info('push: the server sends no push this phone can take');
        return;
      }
      if (token == null || token.isEmpty) return;
      await _api.pushSubscribe(ApiPushSubscribeInput(
        native: ApiPushSubscribeInputNative(
          kind: kind,
          token: token,
          platform: Platform.isIOS ? ApiPushSubscribeInputNativePlatform.ios : ApiPushSubscribeInputNativePlatform.android,
          voip: voip == null || voip.isEmpty ? null : voip,
          draws: Platform.isAndroid ? true : null,   // (Notices.kt draws them, with a Reply button)
        ),
        locale: locator<ConfigService>().locale,
      ));
      _mine = (kind: kind, token: token);
    } catch (e, s) {
      _log.error('push: the server did not take this phone', e, s);
    }
  }

  /// A push while the app is open: calls normally come by the stream; this one covers a stream that is down.
  void _whileOpen(RemoteMessage m) {
    final d = m.data;
    if (d['kind'] != 'call' || d['id'] is! String) return;
    unawaited(_calls.rungFromPush(id: d['id'] as String, from: '${d['from'] ?? ''}', video: d['video'] == '1').then((ok) {
      if (!ok) return;
      _calls.ringHere();   // rings on the app's own screen
    }));
  }

  /// What the user did on the phone's own call screen.
  Future<void> _onRing(CallEvent? e) async {
    switch (e) {
      case CallEventActionCallIncoming(:final callKitParams):
        final call = OcRing.callOf(callKitParams.extra);
        if (call == null) return;
        final ok = await _calls.rungFromPush(id: call.id, from: call.from, video: call.video);
        // the app is in front: ring on its own call screen instead (iPhones get a VoIP ring even then)
        if (ok && _state == AppLifecycleState.resumed) {
          await OcRing.end(call.id);
          _calls.ringHere();
        }
      case CallEventActionCallAccept(:final callKitParams):
        final call = OcRing.callOf(callKitParams.extra);
        if (call != null) await _calls.acceptRung(id: call.id, from: call.from, video: call.video);
      case CallEventActionCallDecline(:final callKitParams):
        final call = OcRing.callOf(callKitParams.extra);
        if (call != null) await _calls.declineRung(call.id, from: call.from);
      case CallEventActionCallEnded(:final callKitParams):
        final call = OcRing.callOf(callKitParams.extra);
        if (call != null) await _calls.endedOnPhone(call.id);
      case CallEventActionDidUpdateDevicePushTokenVoip():
        await _send();
      default:
    }
  }

  /// A call answered on the phone's own screen while the app was closed: the app has just started, answer it.
  Future<void> _pickUp() async {
    try {
      for (final p in await FlutterCallkitIncoming.activeCalls()) {
        final call = OcRing.callOf(p.extra);
        if (call == null) continue;
        if (p.isAccepted) {
          await _calls.acceptRung(id: call.id, from: call.from, video: call.video);
        } else {
          await _calls.rungFromPush(id: call.id, from: call.from, video: call.video);
        }
      }
    } catch (e) {
      _log.warn('push: calls on the phone screen could not be read', e);
    }
  }

  /// Before signing out: this phone stops getting notifications and calls for the account.
  Future<void> off() async {
    if (!_on) return;
    final mine = _mine;
    _mine = null;
    if (mine != null) {
      try {
        await _api.pushUnsubscribe(ApiPushUnsubscribeInput(native: ApiPushUnsubscribeInputNative(kind: mine.kind, token: mine.token))).timeout(const Duration(seconds: 5));
      } catch (e) {
        _log.warn('push: the server did not forget this phone', e);
      }
    }
    try {
      await FlutterCallkitIncoming.endAllCalls();
    } catch (_) {}
    for (final s in [_ringSub, _tokenSub, _msgSub]) {
      unawaited(s?.cancel());
    }
    _ringSub = _tokenSub = _msgSub = null;
    WidgetsBinding.instance.removeObserver(this);
    locator<ConfigService>().removeListener(_words);
    _on = false;
  }
}
