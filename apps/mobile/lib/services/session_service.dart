import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_limits.dart';
import '../constants/oc_storage_keys.dart';
import '../models/pending_reset.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'logger_service.dart';
import 'storage_service.dart';

/// Who is signed in on this phone: the token (kept in the keychain / keystore), its expiry, the name.
/// Members sign in with `login`; team accounts with `teamLogin` (docs/CHAT-MOBILE-API.md §3). Reactive: views that
/// depend on it rebuild when someone signs in or out.
class SessionService with ListenableServiceMixin {
  SessionService() {
    listenToReactiveValues([_token, _name, _reset]);
  }

  final _storage = locator<StorageService>();
  final _log = locator<LoggerService>();
  OcApi get _api => locator<ApiService>().api;

  final _token = ReactiveValue<String?>(null);
  final _name = ReactiveValue<String?>(null);
  final _reset = ReactiveValue<PendingReset?>(null);
  int? _exp;
  bool _team = false;

  /// a password reset asked on this phone and not finished
  PendingReset? get pendingReset => _reset.value;

  String? get token => _token.value;
  String? get name => _name.value;
  bool get signedIn => _token.value != null;

  /// a team account (back office) rather than a member
  bool get team => _team;

  /// token expiry
  DateTime? get expiresAt => _exp == null ? null : DateTime.fromMillisecondsSinceEpoch(_exp! * 1000);

  /// at app start: the sign-in kept on the phone, renewed when it ends within a week, forgotten when it already ended
  Future<void> restore() async {
    _token.value = await _storage.readSecret(OcStorageKeys.token);
    _exp = int.tryParse(await _storage.readSecret(OcStorageKeys.tokenExp) ?? '');
    _name.value = await _storage.readSecret(OcStorageKeys.name);
    _team = await _storage.readSecret(OcStorageKeys.team) == '1';
    _reset.value = PendingReset.decode(await _storage.readSecret(OcStorageKeys.reset));
    final exp = expiresAt;
    if (token == null) return;
    if (exp != null && exp.isBefore(DateTime.now())) return ended();   // (before anything is on screen: no callback)
    if (!_team && exp != null && exp.difference(DateTime.now()) < OcLimits.refreshBefore) {
      try {
        final r = await _api.refresh();
        await _keep(r.token, r.exp, r.name, team: false);
      } catch (e) {
        _log.warn('session: refresh failed', e);   // still valid for now; try again next start
      }
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    final r = await _api.login(ApiLoginInput(email: email.trim().toLowerCase(), password: password));
    await _keep(r.token, r.exp, r.name, team: false);
  }

  Future<void> signUp({required String name, required String email, required String password, String? gradient}) async {
    final r = await _api.signup(ApiSignupInput(name: name, email: email.trim().toLowerCase(), password: password, gradient: gradient));
    await _keep(r.token, r.exp, r.name, team: false);
  }

  /// a team account (the back office's email and password)
  Future<void> signInTeam({required String email, required String password}) async {
    final r = await _api.teamLogin(ApiTeamLoginInput(email: email.trim().toLowerCase(), password: password));
    final user = r.user;
    await _keep(r.token, r.exp, user.name ?? user.email, team: true);
  }

  /// "forgot password": ask the team; the request is kept on this phone
  Future<PendingReset> askReset({required String email, String? note}) async {
    final clean = email.trim().toLowerCase();
    final r = await _api.forgot(ApiForgotInput(email: clean, note: note == null || note.trim().isEmpty ? null : note.trim()));
    final p = PendingReset(id: r.id, secret: r.token, email: clean, at: DateTime.now());
    await _setReset(p);
    return p;
  }

  /// how the request is going (pending, approved, denied, done, expired); none kept → null
  Future<ApiResetStatusResultStatus?> resetStatus() async {
    final p = pendingReset;
    if (p == null) return null;
    final r = await _api.resetStatus(ApiResetStatusInput(id: p.id, token: p.secret));
    return r.status;
  }

  /// forget the request on this phone (cancelled, refused, expired)
  Future<void> dropReset() => _setReset(null);

  /// the last step of "forgot password": the team approved, the member picks a new password (signs in)
  Future<String> finishReset({required String password}) async {
    final p = pendingReset;
    if (p == null) throw StateError('no password reset on this phone');
    final r = await _api.reset(ApiResetInput(id: p.id, token: p.secret, password: password));
    await _keep(r.token, r.exp, r.name, team: false);
    await _setReset(null);
    return r.name;
  }

  /// accept the house rules (A9); needed before posting
  Future<void> acceptRules() => _api.rules();

  Future<void> _setReset(PendingReset? p) async {
    _reset.value = p;
    await _storage.writeSecret(OcStorageKeys.reset, p?.encode());
  }

  /// sign out here and on the server (the token stops working). Notifications must be turned off before (PushService).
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
    _team = false;
    _token.value = null;
    _name.value = null;
    for (final k in [OcStorageKeys.token, OcStorageKeys.tokenExp, OcStorageKeys.name, OcStorageKeys.team]) {
      await _storage.writeSecret(k, null);
    }
    if (byServer && was) onEndedByServer?.call();
  }

  /// my name changed (profile)
  Future<void> renamed(String name) async {
    _name.value = name;
    await _storage.writeSecret(OcStorageKeys.name, name);
  }

  Future<void> _keep(String token, int? exp, String name, {required bool team}) async {
    _exp = exp;
    _team = team;
    _name.value = name;
    _token.value = token;
    await _storage.writeSecret(OcStorageKeys.token, token);
    await _storage.writeSecret(OcStorageKeys.tokenExp, exp?.toString());
    await _storage.writeSecret(OcStorageKeys.name, name);
    await _storage.writeSecret(OcStorageKeys.team, team ? '1' : null);
  }
}
