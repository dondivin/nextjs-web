import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/oc_brand.dart';
import '../constants/oc_env.dart';
import '../constants/oc_storage_keys.dart';
import '../models/chat_room.dart';
import '../utils/patient.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api/http_transport.dart';

/// The phone's own ringing screen for a call (CallKit on iPhones, a full-screen call notification on Android), shown
/// from a push when the app is closed or in the background. Plain static code: it also runs in the background
/// isolate Android starts for a push, where the app's services don't exist.
///
/// The ring's id is the call id made into a UUID (CallKit needs one), and the call id travels in `extra`.
class OcRing {
  OcRing._();

  /// a call id (24 hex) as the UUID the system ringing screen needs; the same call always gives the same UUID
  static String uuidOf(String callId) {
    final h = callId.toLowerCase().padRight(32, '0').substring(0, 32);
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// what a ring or a ring event carries: the call id, who calls, video or not
  static ({String id, String from, String name, bool video})? callOf(Map<dynamic, dynamic>? extra) {
    final id = extra?['callId'], from = extra?['from'];
    if (id is! String || from is! String || id.isEmpty) return null;
    return (id: id, from: from, name: '${extra?['name'] ?? ''}', video: extra?['video'] == true || extra?['video'] == '1');
  }

  /// Ring for a call. [texts]: the button words in the phone's language (the push brings them).
  /// [photo]: their picture's address, [tint]: the colours behind their initials without one, [said]: "Incoming voice call"
  /// (Rings.kt draws them on Android; an iPhone's call screen shows the name only).
  static Future<void> show({required String id, required String from, required String name, required bool video, String? photo, String? tint, String? said, Map<String, String> texts = const {}}) {
    rings(id);
    return FlutterCallkitIncoming.showCallkitIncoming(CallKitParams(
        id: uuidOf(id),
        nameCaller: name,
        avatar: photo,
        appName: OcBrand.name,
        handle: name,
        type: video ? 1 : 0,
        duration: 45000, // the server gives up after 45 s: missed
        extra: {'callId': id, 'from': from, 'name': name, 'video': video, 'tint': ?tint, 'said': ?said},
        missedCallNotification: NotificationParams(showNotification: true, isShowCallback: false, subtitle: texts['missed']),
        callingNotification: const NotificationParams(showNotification: false),
        android: AndroidParams(
          isCustomNotification: true,
          isShowLogo: false,
          ringtonePath: 'system_ringtone_default',
          backgroundColor: '#0E1512',
          actionColor: '#25D366',
          textColor: '#FFFFFF',
          isShowFullLockedScreen: true,
          isImportant: true,
          textAccept: texts['accept'],
          textDecline: texts['decline'],
        ),
        ios: IOSParams(handleType: 'generic', supportsVideo: true, supportsDTMF: false, supportsHolding: false, supportsGrouping: false, supportsUngrouping: false, maximumCallGroups: 1, maximumCallsPerCallGroup: 1, includesCallsInRecents: true, ringtonePath: 'system_ringtone_default'),
      ));
  }

  /// the calls whose ring this app took away itself
  static final _byUs = <String>{};

  /// The phone tells every end of a ring as if the person had pressed Decline or Hang up, also the ones asked for by
  /// [end]: those are not a wish to end the call.
  static bool endedByUs(String callId) => _byUs.contains(callId);

  /// It rings (again): from now on Decline and Hang up are the person's.
  static void rings(String callId) => _byUs.remove(callId);

  /// The ring (or the system's call) for this call goes away.
  static Future<void> end(String callId) async {
    _byUs.add(callId);
    try {
      await FlutterCallkitIncoming.endCall(uuidOf(callId));
    } catch (_) {}
  }

  /// The call is talking: the system screen counts time (iPhones).
  static Future<void> connected(String callId) async {
    try {
      await FlutterCallkitIncoming.setCallConnected(uuidOf(callId));
    } catch (_) {}
  }

  /// Who calls, in a push: `caller` on Android (Google keeps the name `from` for itself and refuses a push that uses
  /// it), `from` in Apple's.
  static String callerOf(Map<String, dynamic> data) => '${data['caller'] ?? data['from'] ?? ''}';

  /// a picture's address: on the app's own server when it names none
  static String? _whole(String? url) => url == null || !url.startsWith('/') ? url : OcEnv.apiBase + url;

  /// A push data message: ring for a call, stop ringing for one that ended (missed / caller hung up).
  static Future<void> fromPush(Map<String, dynamic> data) async {
    final kind = data['kind'], id = data['id'];
    if (id is! String || id.isEmpty) return;
    if (kind == 'call') {
      await show(
        id: id,
        from: callerOf(data),
        photo: _whole(data['pic'] as String?),
        tint: data['tint'] as String?,
        said: data['body'] as String?,
        name: '${data['name'] ?? data['title'] ?? ''}',
        video: data['video'] == '1',
        texts: {for (final k in ['accept', 'decline', 'missed']) if (data[k] is String) k: data[k] as String},
      );
    } else if (kind == 'missedCall' || kind == 'callTaken') {   // (over, or answered on another device of mine)
      await end(id);
    }
  }
}

/// Decline pressed on the ring while the app is closed (Android): nothing of the app runs then but this isolate, so it
/// tells the server itself, or the caller would hear it ring until the 45 s are over. When the app runs too, both tell
/// it: the second one changes nothing. A call in a group only stops ringing here; who adds me to a call is told.
Future<void> ocDeclineWhileClosed(CallEvent? e, {Future<String?> Function()? token, OcTransport? transport}) async {
  if (e is! CallEventActionCallDecline) return;
  final call = OcRing.callOf(e.callKitParams.extra);
  if (call == null || OcRoomIds.isGroup(call.from) && !OcRoomIds.isCall(call.from)) return;
  if (OcRoomIds.isCall(call.from)) return _whileClosed('the decline', token, transport, (api) => api.gcallDecline(ApiGcallDeclineInput(id: call.id)));
  await _whileClosed('the decline', token, transport, (api) => api.callEnd(ApiCallEndInput(id: call.id, reason: ApiCallEndInputReason.decline)));
}

/// The ring is on this phone's screen while the app is closed: the caller's phone may say "Ringing" (until then it says
/// "Calling"). Not when notifications are off here: then nothing shows. Nobody waits for one phone of a group.
Future<void> ocRingsWhileClosed(Map<String, dynamic> data, {Future<bool> Function()? shows, Future<String?> Function()? token, OcTransport? transport}) async {
  final id = data['id'];
  if (data['kind'] != 'call' || id is! String || id.isEmpty || OcRoomIds.isGroup(OcRing.callerOf(data))) return;
  await _whileClosed('the ringing', token, transport, (api) async {
    return await (shows ?? _noticesOn)() ? await api.callRing(ApiCallRingInput(id: id)) : null;
  });
}

Future<bool> _noticesOn() async => (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus == AuthorizationStatus.authorized;

/// One call to the server without the app's services, with the sign-in kept on the phone.
Future<void> _whileClosed(String what, Future<String?> Function()? token, OcTransport? transport, Future<Object?> Function(OcApi api) tell) async {
  try {
    final t = await (token ?? () => const FlutterSecureStorage().read(key: OcStorageKeys.token))();
    if (t == null) return;
    final api = OcApi(transport ?? OcHttpTransport(baseUrl: OcEnv.apiBase, token: () => t, locale: () => 'en'));
    await ocPatient(() => tell(api), whileTrue: () => true);   // (a phone just woken by the push has no network yet)
  } catch (e) {
    debugPrint('push: $what did not reach the server ($e)');
  }
}

StreamSubscription<CallEvent?>? _pressed;

/// Android: a push that arrives while the app is closed or in the background (its own isolate). Only calls are handled
/// here; Notices.kt draws the message notifications.
@pragma('vm:entry-point')
Future<void> ocPushInBackground(RemoteMessage m) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  try {
    if (m.data['kind'] == 'call') _pressed ??= FlutterCallkitIncoming.onEvent.listen((e) => unawaited(ocDeclineWhileClosed(e)), onError: (_) {});
    await OcRing.fromPush(m.data);
    await ocRingsWhileClosed(m.data);
  } catch (e) {
    debugPrint('push: the ring could not be shown ($e)');
  }
}
