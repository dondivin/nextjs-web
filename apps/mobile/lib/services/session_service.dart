import 'dart:async';

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_limits.dart';
import '../constants/oc_storage_keys.dart';
import '../models/auth_flow.dart';
import '../models/oc_error.dart';
import '../models/oc_renew.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'device_key_service.dart';
import 'device_service.dart';
import 'logger_service.dart';
import 'storage_service.dart';

/// Who is signed in on this phone: the token (kept in the keychain / keystore), its expiry, the name.
/// Members sign in by code (`auth-*`, docs/CHAT-MOBILE-API.md §8.11: email → code → two-step password or a name for
/// a new account; one main phone, and the devices it approved). Team accounts do not sign in on the phone (back office). Reactive: views that depend on it
/// rebuild when someone signs in or out, and as a code sign-in moves on.
class SessionService with ListenableServiceMixin {
  SessionService() {
    listenToReactiveValues([_token, _name, _flow]);
  }

  final _storage = locator<StorageService>();
  final _log = locator<LoggerService>();
  OcApi get _api => locator<ApiService>().api;

  final _token = ReactiveValue<String?>(null);
  final _name = ReactiveValue<String?>(null);
  final _flow = ReactiveValue<OcAuthFlow?>(null);
  int? _exp;

  /// the code sign-in in progress (memory only)
  OcAuthFlow? get flow => _flow.value;

  String? get token => _token.value;
  String? get name => _name.value;
  bool get signedIn => _token.value != null;

  /// token expiry
  DateTime? get expiresAt => _exp == null ? null : DateTime.fromMillisecondsSinceEpoch(_exp! * 1000);

  /// at app start: the sign-in kept on the phone. A token that has run out (or runs out within a day) is renewed with the
  /// key of this phone, without a code; the sign-in ends only when the server says so (see [renew]). A sign-in from before
  /// keys (no key on the server yet) is renewed the old way and gets its key now.
  Future<void> restore() async {
    _token.value = await _storage.readSecret(OcStorageKeys.token);
    _exp = int.tryParse(await _storage.readSecret(OcStorageKeys.tokenExp) ?? '');
    _name.value = await _storage.readSecret(OcStorageKeys.name);
    final exp = expiresAt;
    if (token == null) return;
    final keyed = await _keyOnServer();
    if (exp != null && exp.isBefore(DateTime.now())) {
      // (before anything is on screen: no callback). Offline or a busy server: stay signed in, the next call renews it.
      if (await renew() == OcRenew.revoked) await ended();
      return;
    }
    if (exp != null && exp.difference(DateTime.now()) < OcLimits.refreshBefore) {
      if (keyed) {
        if (await renew() == OcRenew.revoked) await ended();
      } else {
        try {
          final r = await _api.refresh();
          await _keep(r.token, r.exp, r.name);
        } catch (e) {
          _log.warn('session: refresh failed', e); // still valid for now; try again next start
        }
      }
    }
    if (!keyed) unawaited(_giveKey());
  }

  Future<bool> _keyOnServer() async => await locator<DeviceKeyService>().exists() && await _storage.readSecret(OcStorageKeys.deviceKeyOnServer) == '1';

  /// A sign-in from before keys: send the public key of this phone (the server accepts it once, for this session).
  Future<void> _giveKey() async {
    try {
      await _api.deviceKeySet(ApiDeviceKeySetInput(key: await locator<DeviceKeyService>().publicKey()));
      await _storage.writeSecret(OcStorageKeys.deviceKeyOnServer, '1');
    } on OcError catch (e) {
      _log.warn('session: the device key was not accepted (${e.status})', e);   // 409: the server has one; offline: next start
    }
  }

  Future<OcRenew>? _renewing;

  /// A new token with the key of this phone: it signs "I am device X, now" and the server answers with a token. No code, no
  /// screen. One at a time (calls that fail together wait for the same answer). [OcRenew.revoked] = this sign-in is over
  /// (the server no longer knows this phone as the account's device, or there is no key to ask with): the caller signs out.
  Future<OcRenew> renew() => _renewing ??= _renew().whenComplete(() => _renewing = null);

  Future<OcRenew> _renew() async {
    if (!await _keyOnServer()) return OcRenew.revoked;
    try {
      final id = await locator<DeviceService>().id();
      final proof = await locator<DeviceKeyService>().proof(id);
      final r = await _api.sessionRenew(ApiSessionRenewInput(device: id, at: proof.at, sig: proof.sig));
      await _keep(r.token, r.exp, r.name);
      return OcRenew.renewed;
    } on OcError catch (e) {
      if (e.status == 401) return OcRenew.revoked;
      _log.warn('session: renew failed (${e.status})', e);   // offline, busy, or this phone's clock is off
      return OcRenew.unknown;
    }
  }

  /// before a long call (the live stream): a token that runs out within a day is renewed first
  Future<void> ensureFresh() async {
    final exp = expiresAt;
    if (!signedIn || exp == null || exp.difference(DateTime.now()) >= OcLimits.refreshBefore) return;
    if (await renew() == OcRenew.revoked) await ended(byServer: true);
  }

  // ---- code sign-in (members) ----
  /// Step 1: ask for a code for [email]. It goes by email, or is shown on the device signed in now.
  Future<OcAuthFlow> startCode(String email) async {
    final typed = email.trim().toLowerCase();
    final r = await _api.authStart(ApiAuthStartInput(email: typed, device: await locator<DeviceService>().describe()));
    return _flow.value = OcAuthFlow(
      id: r.id,
      token: r.token,
      email: typed,   // (the server's answer hides a part of it: I couldn't see a letter I got wrong)
      byEmail: r.via != ApiAuthStartResultVia.device,
      device: r.device?.name,
      resendAt: DateTime.now().add(Duration(seconds: r.resendIn)),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(r.expiresAt),
    );
  }

  OcAuthFlow get _f => flow ?? (throw StateError('no code sign-in in progress'));

  /// a new code ([byEmail]: by email, also when it was shown on the other device)
  Future<void> resendCode({bool byEmail = false}) async {
    final f = _f;
    final r = await _api.authResend(ApiAuthResendInput(id: f.id, token: f.token, via: byEmail ? ApiAuthStartInputVia.email : null));
    _flow.value = f.copyWith(
      byEmail: r.via != ApiAuthStartResultVia.device,
      resendAt: DateTime.now().add(Duration(seconds: r.resendIn)),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(r.expiresAt),
    );
  }

  /// Step 2: the code typed, or the sign-in link opened (the whole link). Done → signed in; `password` → the
  /// two-step password ([flow] has its hint); `devices` → keep my main phone too? ([useBoth]); `name` → a new account.
  Future<ApiAuthStepNext> verifyCode({String? code, String? link}) async {
    final f = _f;
    final r = await _api.authVerify(ApiAuthVerifyInput(id: f.id, token: f.token, code: code, link: link));
    if (r.next == ApiAuthStepNext.done) {
      await _signedInByCode(r.token, r.exp, r.name);
    } else if (r.next == ApiAuthStepNext.devices) {
      _askBoth(r.device?.name, r.both, r.max);
    } else if (r.next == ApiAuthStepNext.password) {
      _flow.value = f.copyWith(hint: r.hint, resetAt: r.resetAt == null ? null : DateTime.fromMillisecondsSinceEpoch(r.resetAt!));
    }
    return r.next;
  }

  /// the two-step password (after the code): signed in, or `devices` as in [verifyCode]
  Future<ApiAuthStepNext> twoStep(String password) async {
    final f = _f;
    final r = await _api.authPassword(ApiAuthPasswordInput(id: f.id, token: f.token, password: password));
    if (r.next == ApiAuthPasswordResultNext.devices) {
      _askBoth(r.device?.name, r.both, r.max);
      return ApiAuthStepNext.devices;
    }
    await _signedInByCode(r.token, r.exp, r.name);
    return ApiAuthStepNext.done;
  }

  void _askBoth(String? main, bool? both, int? max) => _flow.value = _f.copyWith(main: main ?? '', bothOk: both ?? false, max: max ?? 0);

  /// Last step when the code came from my main phone: keep it signed in too (this device is linked to it, [linkedNow]), or
  /// only this device (the others are signed out).
  Future<void> useBoth(bool both) async {
    final f = _f;
    final r = await _api.authDevices(ApiAuthDevicesInput(id: f.id, token: f.token, both: both));
    await _signedInByCode(r.token, r.exp, r.name);
    _linkedNow = r.linked == true;
  }

  bool _linkedNow = false;

  /// this device has just been signed in as a linked one: it waits for the main phone's approval
  bool get linkedNow => _linkedNow;

  /// forgot the two-step password: removed on the date given, unless the signed-in device stops it
  Future<DateTime?> forgotTwoStep() async {
    final f = _f;
    final r = await _api.authPasswordForgot(ApiAuthPasswordForgotInput(id: f.id, token: f.token));
    final at = r.resetAt == null ? null : DateTime.fromMillisecondsSinceEpoch(r.resetAt!);
    _flow.value = f.copyWith(resetAt: at);
    return at;
  }

  /// a new account: its name, @username (left out: the server makes one), about and colours
  Future<void> finishName({required String name, String? username, String? about, String? gradient}) async {
    final f = _f;
    final r = await _api.authName(ApiAuthNameInput(id: f.id, token: f.token, name: name, username: username, about: about, gradient: gradient));
    await _signedInByCode(r.token, r.exp, r.name);
  }

  String? _link;

  /// The sign-in link of the email was opened on this phone (DeepLinkService): the code screen sends it. False: no
  /// sign-in in progress here (the link was opened on another phone, or too late): type the code.
  bool openLink(String link) {
    if (flow == null) return false;
    _link = link;
    notifyListeners();
    return true;
  }

  /// the link opened, once
  String? takeLink() {
    final l = _link;
    _link = null;
    return l;
  }

  /// back to the email (the sign-in in progress is dropped here; it ends by itself on the server)
  void cancelCode() => _flow.value = null;

  Future<void> _signedInByCode(String? token, int? exp, String? name) async {
    if (token == null) throw StateError('signed in without a token');
    _linkedNow = false;
    await _keep(token, exp, name ?? '');
    await _storage.writeSecret(OcStorageKeys.deviceKeyOnServer, '1');   // (`auth-start` sent this phone's public key)
    _flow.value = null;
  }

  /// record the Terms and agreements as accepted (sign-up ticks it)
  Future<void> acceptRules() => _api.rules();

  /// sign out here and on the server (the token stops working). StartService.signedOut then turns notifications off (PushService).
  Future<void> signOut() async {
    try {
      if (signedIn) await _api.logout();
    } catch (e) {
      _log.warn('session: logout call failed', e);
    }
    await ended();
  }

  /// J5: delete my account on the server for good, then forget the sign-in here (errors reach the screen)
  Future<void> deleteAccount() async {
    await _api.deleteAccount(const ApiDeleteAccountInput(confirm: ApiDeleteAccountInputConfirm.dELETE));
    await ended();
  }

  /// called when the server ended the sign-in by itself (StartService: back to the start screens)
  void Function()? onEndedByServer;

  /// The sign-in ended: forget it on this phone. [byServer]: the server refused the token (expired, revoked):
  /// [onEndedByServer] runs.
  Future<void> ended({bool byServer = false}) async {
    final was = signedIn;
    _exp = null;
    _token.value = null;
    _name.value = null;
    for (final k in [OcStorageKeys.token, OcStorageKeys.tokenExp, OcStorageKeys.name, OcStorageKeys.team, OcStorageKeys.deviceKeyOnServer]) {
      await _storage.writeSecret(k, null);
    }
    if (byServer && was) onEndedByServer?.call();
  }

  /// my name changed (profile)
  Future<void> renamed(String name) async {
    _name.value = name;
    await _storage.writeSecret(OcStorageKeys.name, name);
  }

  Future<void> _keep(String token, int? exp, String name) async {
    _exp = exp;
    _name.value = name;
    _token.value = token;
    await _storage.writeSecret(OcStorageKeys.token, token);
    await _storage.writeSecret(OcStorageKeys.tokenExp, exp?.toString());
    await _storage.writeSecret(OcStorageKeys.name, name);
    await _storage.writeSecret(OcStorageKeys.team, null); // (an older version kept a team flag here)
  }
}
