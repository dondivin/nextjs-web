import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';
// ignore: implementation_imports
import 'package:libsignal_protocol_dart/src/invalid_message_exception.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/links.dart';
import '../app/app.locator.dart';
import '../models/gif.dart';
import '../models/place.dart';
import '../models/chat_room.dart';
import '../models/oc_error.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api/oc_watch.dart';
import 'api_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'db/oc_database.dart';
import 'db/oc_repositories.dart';
import 'e2ee/oc_linked.dart';
import 'e2ee/oc_sealed.dart';
import 'e2ee/oc_signal_store.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'oc_no_backup.dart';
import 'oc_pictures.dart';
import 'story_service.dart';
import 'sync_service.dart';
import 'transfer_service.dart';

/// What a queued message became once sealed (kept in its queue row: a retry sends the same bytes).
class OcSealedSend {
  const OcSealedSend({required this.cipher, required this.envelope, this.fileId});
  final ApiCipher cipher;
  final OcEnvelope envelope;
  final String? fileId;

  Map<String, Object?> toJson() => {'cipher': cipher.toJson(), 'env': envelope.toJson(), if (fileId != null) 'file': fileId};
  static OcSealedSend fromJson(Map<String, Object?> j) => OcSealedSend(
        cipher: ApiCipher.fromJson((j['cipher'] as Map).cast<String, Object?>()),
        envelope: OcEnvelope.fromJson((j['env'] as Map).cast<String, Object?>()),
        fileId: j['file'] as String?,
      );
}

/// one device that sealed things go to: the member and its number (1 = the main phone)
typedef OcAt = ({String uid, int n});

/// a view-once photo, open: in memory only
typedef OcOncePhoto = ({Uint8List bytes, String caption});

/// Why a sealed message shows nothing yet: [opening] (a moment, its words aren't needed), [waiting] (for its key or
/// another device of mine: it may take long), [never] (it can't be opened on this phone).
enum OcUnopened { opening, waiting, never }

/// End-to-end encryption on the phone (docs/CHAT-MOBILE-API.md §8.12): Signal sessions (X3DH + Double Ratchet) for
/// private chats, Sender Keys for encrypted groups, AES-GCM for attachments. The server only ever holds public keys
/// and sealed bytes.
///
/// - **Keys**: made once per sign-in on this phone, uploaded with 100 one-time pre-keys (more when `keysLow`).
/// - **Sending** (SyncService, from the send queue): [sealQueued] seals a message when it goes to a private chat
///   whose other side has keys (else it goes plain: an older app) or to an encrypted group (always). The sealed form
///   is kept in the queue row, so a retry sends the same bytes; what it says is kept on the phone ([rememberMine]):
///   my own sealed messages can't be opened again (they were sealed for the others).
/// - **Showing**: ChatService passes every message through [show]. A sealed one is opened once (a Signal message
///   opens only once), in order, and what it says is kept (E2eePlain, by id and digest: an edit is opened again).
///   Until then, or when this phone can't open it, a line says so. Attachments are downloaded, checked (SHA-256)
///   and decrypted into the app's own folder.
/// - **Groups**: my sender key goes to each member (a sealed box, `inbox-send`) before my first message, to new
///   members later, and a new key is made when someone left. Others' keys come from `inbox`.
/// - **Identity changes** (`keyChanged`, or sync's `keyChanged`): the session and their sender keys go, my sender
///   keys go to them again, and the chat says "security code changed".
/// - **Several devices** (docs/ENCRYPTION.md, "Linked devices"): each has its own keys. A private message is sealed for the
///   other person's main phone (`b`) and once more for each linked device of theirs and other device of mine (`to`); my
///   group sender key goes to every device. A linked device counts only with the main phone's signature ([_learn]). What
///   this device can't open it asks my others for ([_askFor]). DevicesService does the rest (linking, what I read…).
class E2eeService {
  final _log = locator<LoggerService>();
  late final _repo = E2eeRepository();
  late final store = OcSignalStore(_repo);
  OcApi get _api => locator<ApiService>().api;
  String _t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);

  /// where opened attachments go (tests: a temporary folder)
  static Future<Directory> Function() mediaDir = () async => OcNoBackup.keepOut(Directory('${(await getApplicationSupportDirectory()).path}/${OcNoBackup.sealedFiles}'));

  /// one-time pre-keys per upload
  static const preKeyBatch = 100;

  String? _uid;
  StreamSubscription<ApiStreamEvent>? _live;
  StreamSubscription<OcSyncEvent>? _syncSub;
  Future<void>? _starting;

  /// the signed-in member (null: signed out, or a team account: no encryption)
  String? get uid => _uid;

  // ---- this device among mine ----
  int _n = ocMainDevice;
  Set<int> _others = {};

  /// the server says I have no other device (null: not asked yet)
  bool? _alone;
  bool _unapproved = false;

  /// this device's number (1 = the main phone)
  int get number => _n;

  /// this is a device linked to the main phone
  bool get linked => _n != ocMainDevice;

  /// linked, but the main phone hasn't approved it yet: nothing can be sealed or opened here
  bool get unapproved => _unapproved;

  /// the numbers of my other devices (approved)
  Set<int> get others => _others;

  /// on the main phone: the id of a device that waits for my approval (null: none)
  String? get toApprove => _toApprove;
  String? _toApprove;

  final _mineChanged = StreamController<void>.broadcast();

  /// [number], [unapproved] or [others] may have changed
  Stream<void> get mineChanged => _mineChanged.stream;

  /// a box from another device of mine: DevicesService takes what isn't about sealed messages
  Future<void> Function(int from, Map<String, Object?> what)? onOwn;

  /// completes once the current [start] (key check + inbox) finishes
  Future<void> get ready => _starting ?? Future.value();

  // ---- start / stop ----
  /// After a `hello` from the server: keys ready, waiting boxes opened. Team accounts don't use encryption.
  Future<void> start({required String uid, required bool staff}) {
    if (staff) return Future.value();
    if (_uid != uid) {
      _reset();
      _uid = uid;
      store.me = uid;
    }
    _live ??= locator<LiveService>().events.listen(_onEvent);
    _syncSub ??= locator<SyncService>().events.listen(_onSync);
    final f = () async {
      await _ensureLoaded();
      try {
        await _serial(_ensureKeys);
        if (_alone != true || _others.isNotEmpty) await _checkMine();
        await fetchInbox();
        _retryHeld();
      } catch (e) {
        _log.warn('e2ee: keys not ready', e);
      }
    }();
    return _starting = f;
  }

  /// signed out (the database is emptied by SyncService)
  void stop() {
    _reset();
    _uid = null;
    store.me = null;
  }

  void _reset() {
    _plain.clear();
    _byId.clear();
    _changedIds.clear();
    _verified.clear();
    _waiting.clear();
    _pending.clear();
    _hasKeys.clear();
    _members.clear();
    _mine.clear();
    _onceBytes.clear();
    _votes.clear();
    _erased.clear();
    _freed.clear();
    _n = ocMainDevice;
    _others = {};
    _alone = null;
    _unapproved = false;
    _toApprove = null;
    _devices.clear();
    _held.clear();
    _asked.clear();
    _late.clear();
    _saidNo.clear();
    _toAsk.clear();
    _owed.clear();
    _sealedAs.clear();
    _askTimer?.cancel();
    _askTimer = null;
    _loaded = false;
    _loading = null;
    _gen++;
  }

  // ---- one thing at a time (sessions change with every message) ----
  Future<void> _chain = Future.value();
  Future<T> _serial<T>(Future<T> Function() work) {
    final c = Completer<T>();
    _chain = _chain.then((_) async {
      try {
        c.complete(await work());
      } catch (e, s) {
        c.completeError(e, s);
      }
    });
    return c.future;
  }

  // ---- keys ----
  Future<void> _ensureKeys() async {
    if (!await store.hasIdentity()) {
      final made = await Isolate.run(() {
        final pair = generateIdentityKeyPair();
        final reg = generateRegistrationId(false);
        final signed = generateSignedPreKey(pair, 1);
        return (pair: pair.serialize(), reg: reg, signed: signed.serialize());
      });
      await store.setIdentity(IdentityKeyPair.fromSerialized(made.pair), made.reg);
      final signed = SignedPreKeyRecord.fromSerialized(made.signed);
      await store.storeSignedPreKey(signed.id, signed);
      await _upload(full: true);
      return;
    }
    final c = await _api.keysCount();
    await _iAm(c.n, c.waiting);
    _alone = c.others == 0;
    if (c.toApprove != null) {
      _toApprove = c.toApprove;
      _mineChanged.add(null);
    }
    if (!c.identity) {
      await _upload(full: true);   // (the server lost them)
    } else if (c.preKeys < 10) {
      await _upload(full: false);
    }
  }

  Future<void> _upload({required bool full}) async {
    final start = int.tryParse(await _repo.text('nextPreKey') ?? '') ?? 1;
    final keys = await Isolate.run(() => [
          for (final k in generatePreKeys(start, preKeyBatch))
            (id: k.id, bytes: k.serialize(), pub: base64Encode(k.getKeyPair().publicKey.serialize())),
        ]);
    for (final k in keys) {
      await store.storePreKey(k.id, PreKeyRecord.fromBuffer(k.bytes));
    }
    await _repo.setText('nextPreKey', '${start + preKeyBatch}');
    ApiKeysUploadInputSignedPreKey? spk;
    if (full) {
      final s = (await store.loadSignedPreKeys()).last;
      spk = ApiKeysUploadInputSignedPreKey(keyId: s.id, publicKey: base64Encode(s.getKeyPair().publicKey.serialize()), signature: base64Encode(s.signature));
    }
    final c = await _api.keysUpload(ApiKeysUploadInput(
      identityKey: full ? base64Encode((await store.getIdentityKeyPair()).getPublicKey().serialize()) : null,
      registrationId: full ? await store.getLocalRegistrationId() : null,
      signedPreKey: spk,
      preKeys: [for (final k in keys) ApiKeysUploadInputPreKeysItem(keyId: k.id, publicKey: k.pub)],
    ));
    await _iAm(c.n, c.waiting);
    _alone = c.others == 0;
  }

  /// what the server says this device is, kept on the phone
  Future<void> _iAm(int n, bool waiting) async {
    if (n == _n && waiting == _unapproved) return;
    _n = n;
    _unapproved = waiting;
    await _repo.setText('n', '$n');
    await _repo.setText('unapproved', waiting ? '1' : '');
    _bump();
    _mineChanged.add(null);
  }

  /// which other devices I have (and whether this one is approved now)
  Future<void> _checkMine({bool ask = false}) async {
    final me = _uid;
    if (me == null) return;
    await _serial(() async {
      if (ask) {
        final c = await _api.keysCount();
        await _iAm(c.n, c.waiting);
      }
      final now = {for (final d in await _learn([me], maxAge: Duration.zero)) d.n};
      if (now.length == _others.length && now.containsAll(_others)) return;
      _others = now;
      await _repo.setText('others', now.join(','));
      _mineChanged.add(null);
    });
  }

  // ---- which devices ----
  final _devices = <String, ({List<int> all, DateTime at})>{};
  static const _devicesFor = Duration(minutes: 10);

  /// The devices sealed things for [uids] go to (not this one). The server names them; this phone checks them: a linked
  /// one needs the signature of that member's main phone, or it's left out. Notices main phones whose identity is new.
  Future<List<OcAt>> _learn(Iterable<String> uids, {String? room, Duration maxAge = _devicesFor}) async {
    final all = uids.toSet(), t = DateTime.now();
    final ask = [for (final u in all) if (_devices[u] == null || t.difference(_devices[u]!.at) >= maxAge) u];
    if (ask.isNotEmpty) {
      final r = await _api.keysDevices(ApiKeysDevicesInput(uids: ask, room: room));
      for (final u in ask) {
        final list = [for (final d in r.devices) if (d.uid == u) d]..sort((a, b) => a.n.compareTo(b.n));   // (the main phone first)
        _devices[u] = (all: [for (final d in list) if (await _counts(d)) d.n], at: t);
      }
    }
    return [for (final u in all) for (final n in _devices[u]?.all ?? const <int>[]) (uid: u, n: n)];
  }

  /// is this really a device of that member? (its identity is kept then)
  Future<bool> _counts(ApiKeysDevicesResultDevicesItem d) async {
    final at = ocAddress(d.uid, d.n), mine = d.uid == _uid;
    final IdentityKey identity;
    try {
      identity = IdentityKey.fromBytes(base64Decode(d.identityKey), 0);
    } catch (_) {
      return false;
    }
    final had = await store.getIdentity(at);
    final same = had != null && had.getFingerprint() == identity.getFingerprint();
    if (d.n == ocMainDevice) {
      if (same) return true;
      if (mine && had != null) {
        // (a new main phone signs every linked device out: this one would know)
        _log.warn('e2ee: my main phone has another identity than the one compared');
        return false;
      }
      if (had != null) {
        await _forgetSessions(d.uid);
        await _markChanged(d.uid);
      }
      await store.keepIdentity(at, identity);
      return true;
    }
    final main = mine && !linked ? (await store.getIdentityKeyPair()).getPublicKey() : await store.getIdentity(ocAddress(d.uid));
    if (main == null || !OcLinked.signedBy(main, d.linkSig, uid: d.uid, n: d.n, linked: identity.serialize())) {
      _log.warn('e2ee: device ${d.n} of ${d.uid} is not signed by the main phone');
      return false;
    }
    if (same) return true;
    if (had != null) {
      await store.deleteSession(at);
      await store.removeSenderKeysOf(d.uid, n: d.n);
      await _unshare((u, n) => u == d.uid && n == d.n);
    }
    await store.keepIdentity(at, identity);
    return true;
  }

  /// sessions with these devices ([_learn] gave them); those that couldn't be made are left out
  Future<List<OcAt>> _sessions(List<OcAt> list, {String? room}) async {
    final without = [for (final d in list) if (!await store.containsSession(ocAddress(d.uid, d.n))) d];
    for (var i = 0; i < without.length; i += 50) {
      final part = without.skip(i).take(50);
      final r = await _api.keysGet(ApiKeysGetInput(devices: [for (final d in part) '${d.uid}.${d.n}'], room: room));
      await _useBundles(r.bundles);
    }
    return without.isEmpty ? list : [for (final d in list) if (await store.containsSession(ocAddress(d.uid, d.n))) d];
  }

  // ---- linking (DevicesService) ----
  /// The code to compare, on the main phone ([n], [identityKey]: the new device's) or on the new device (both left out).
  /// Null: the keys aren't there yet.
  Future<String?> linkCode({int? n, String? identityKey}) async {
    final me = _uid;
    if (me == null) return null;
    final keys = await _serial(() async {
      if (!await store.hasIdentity()) return null;
      final mine = (await store.getIdentityKeyPair()).getPublicKey().serialize();
      if (n != null) return identityKey == null ? null : (main: mine, linked: base64Decode(identityKey), n: n);
      if (!linked) return null;
      await _learn([me], maxAge: Duration.zero);
      final main = await store.getIdentity(ocAddress(me));
      return main == null ? null : (main: main.serialize(), linked: mine, n: _n);
    });
    if (keys == null) return null;
    return _codeOf(me, keys.n, keys.main, keys.linked);
  }

  // (static: work sent to another isolate must not hold this service)
  static Future<String> _codeOf(String uid, int n, Uint8List main, Uint8List linked) => Isolate.run(() => OcLinked.code(uid: uid, n: n, main: main, linked: linked));

  /// The codes are the same: sign the new device's identity, the one the code was made from.
  Future<void> approve({required String id, required int n, required String identityKey}) async {
    final me = _uid!;
    final sig = OcLinked.sign(await store.getIdentityKeyPair(), uid: me, n: n, linked: base64Decode(identityKey));
    await _api.deviceApprove(ApiDeviceApproveInput(id: id, identityKey: identityKey, sig: sig));
    if (_toApprove == id) _toApprove = null;
    await _checkMine();
  }

  /// a device was linked or removed (theirs, or mine)
  Future<void> devicesChanged(List<String> uids) async {
    for (final u in uids) {
      _devices.remove(u);
    }
    if (!uids.contains(_uid)) return;
    try {
      await _checkMine(ask: true);
      await fetchInbox();
      _retryHeld();
    } catch (e) {
      _log.warn('e2ee: my devices not asked', e);
    }
  }

  // ---- between my own devices ----
  /// Tell my other devices ([to]: that one alone), sealed. Throws [OcError] when the server can't be reached.
  Future<void> tellMine(Map<String, Object?> what, {int? to}) async {
    final me = _uid;
    if (me == null || unapproved) return;
    final plain = Uint8List.fromList(utf8.encode(jsonEncode(what)));
    for (final n in to == null ? _others.toList() : [to]) {
      final box = await _serial(() async {
        await _learn([me]);
        return _sealTo((uid: me, n: n), plain);
      });
      if (box == null) continue;
      try {
        await _api.inboxSend(ApiInboxSendInput(to: me, n: n, kind: ApiInboxItemKind.own, body: base64Encode(box)));
      } on OcError catch (e) {
        if (!e.gone) rethrow;
        _devices.remove(me);   // (that device is no longer there)
      }
    }
  }

  // messages this device can't open: asked from my others, which answer with what they say
  static const askAfter = Duration(milliseconds: 600), answerWithin = Duration(seconds: 30);

  /// asked, by `<id>:<digest>` (that version of the message)
  final _asked = <String, ApiMessage>{};

  /// which of my devices said they don't have it (an answer may come when this app was closed after asking)
  final _saidNo = <String, Set<int>>{};
  final _toAsk = <String>{};
  Timer? _askTimer;

  /// asked of me, but not opened here yet: who wants it
  final _owed = <String, Set<int>>{};

  Future<void> _askFor(String key, ApiMessage m) async {
    if (_others.isEmpty) return _keep(key, m.id, null);
    if (_asked.containsKey(key) || await _nobodyHas(key)) return;
    _asked[key] = m;
    _toAsk.add(key);
    _askTimer ??= Timer(askAfter, () async {
      _askTimer = null;
      final keys = _toAsk.toList();
      _toAsk.clear();
      try {
        for (var i = 0; i < keys.length; i += 200) {
          await tellMine({'k': 'ask', 'keys': keys.skip(i).take(200).toList()});
        }
      } catch (e) {
        _log.warn('e2ee: messages not asked for', e);
        keys.forEach(_asked.remove);   // (again when the chat shows them)
      }
    });
  }

  Future<void> _own(int from, Map<String, Object?> what) async {
    final keys = [for (final x in what['keys'] as List? ?? const []) if (x is String && x.contains(':')) x];
    switch (what['k']) {
      case 'ask':
        await _answer(from, keys);
      case 'copies':
        for (final x in (what['items'] as List).cast<Map<String, Object?>>()) {
          final key = x['key'] as String;
          if (_plain[key] == null) await _keep(key, _idOf(key), OcEnvelope.fromJson((x['env'] as Map).cast<String, Object?>()), exp: (x['exp'] as num?)?.toInt());
          _waiting.remove(key);
        }
      case 'none':
        for (final key in keys) {
          (_saidNo[key] ??= {}).add(from);
          if (_asked.containsKey(key)) await _nobodyHas(key);   // (else once the message is looked at)
        }
      default:
        await onOwn?.call(from, what);
    }
  }

  /// all my other devices said no: the line says it can't be read
  Future<bool> _nobodyHas(String key) async {
    if (!(_saidNo[key]?.containsAll(_others) ?? false)) return false;
    _saidNo.remove(key);
    _asked.remove(key);
    // (a group message whose sender's key hasn't come: it still may)
    if (!_waiting.containsKey(key) && !_plain.containsKey(key)) await _keep(key, _idOf(key), null);
    return true;
  }

  static String _idOf(String key) => key.substring(0, key.lastIndexOf(':'));

  /// what these messages say, for my device [to]; one not opened here yet follows once it is, or "not here" after a while
  Future<void> _answer(int to, List<String> keys) async {
    await _ensureLoaded();
    await _sendCopies(to, [for (final k in keys) if (_plain[k] != null) k]);
    final deleted = await locator<SyncService>().hidden.ids();
    final no = [for (final k in keys) if (_plain[k] == null && (_plain.containsKey(k) || _erased.contains(_idOf(k)) || deleted.contains(_idOf(k)))) k];
    if (no.isNotEmpty) await tellMine({'k': 'none', 'keys': no}, to: to);
    final maybe = [for (final k in keys) if (_plain[k] == null && !no.contains(k)) k];
    if (maybe.isEmpty) return;
    for (final k in maybe) {
      (_owed[k] ??= {}).add(to);
    }
    for (final m in await locator<SyncService>().messages.byIds([for (final k in maybe) _idOf(k)])) {
      if (m.cipher != null) show(m);   // (opens it)
    }
    Timer(answerWithin, () {
      final left = [for (final k in maybe) if (_owed[k]?.remove(to) ?? false) k];
      if (left.isNotEmpty) unawaited(tellMine({'k': 'none', 'keys': left}, to: to).catchError((Object e) => _log.warn('e2ee: not answered', e)));
    });
  }

  /// a box holds 64 KB: about this much of what messages say goes in one
  static const _boxful = 30 * 1024;

  Future<void> _sendCopies(int to, List<String> keys) async {
    if (keys.isEmpty) return;
    var items = <Map<String, Object?>>[], size = 0;
    Future<void> flush() async {
      if (items.isEmpty) return;
      await tellMine({'k': 'copies', 'items': items}, to: to);
      items = [];
      size = 0;
    }

    final exp = {for (final m in await locator<SyncService>().messages.byIds([for (final k in keys) _idOf(k)])) m.id: m.exp};
    for (final key in keys) {
      final env = _plain[key];
      if (env == null) continue;
      var x = <String, Object?>{'key': key, 'env': env.kept.toJson(), 'exp': ?exp[_idOf(key)]};
      var n = utf8.encode(jsonEncode(x)).length;
      if (n > _boxful) {
        x = ocWithoutThumbs(x) as Map<String, Object?>;
        n = utf8.encode(jsonEncode(x)).length;
      }
      if (size + n > _boxful) await flush();
      items.add(x);
      size += n;
    }
    await flush();
  }

  // couldn't be opened because the server wasn't reached: again later
  final _held = <String, ApiMessage>{};

  void _retryHeld() {
    final list = Map.of(_held);
    _held.clear();
    list.forEach(_enqueue);
  }

  /// does [other] have keys (an up-to-date app)? A session is made at once with the bundle (its pre-key is used).
  final _hasKeys = <String, ({bool on, DateTime at})>{};

  Future<bool> _ensureSession(String other, {String? room}) async {
    if (await store.containsSession(ocAddress(other))) return true;
    final known = _hasKeys[other];
    if (known != null && !known.on && DateTime.now().difference(known.at) < const Duration(minutes: 10)) return false;
    final r = await _api.keysGet(ApiKeysGetInput(uid: other, room: room));
    await _useBundles(r.bundles);
    for (final m in r.missing) {
      _hasKeys[m] = (on: false, at: DateTime.now());
    }
    return r.bundles.any((b) => b.uid == other);
  }

  Future<void> _useBundles(List<ApiKeyBundle> list) async {
    for (final b in list) {
      try {
        final identity = IdentityKey.fromBytes(base64Decode(b.identityKey), 0);
        final n = b.n ?? ocMainDevice, at = ocAddress(b.uid, n);
        // (a linked device and my own: [_learn] checked and kept their identity; another one is refused below)
        if (n == ocMainDevice && b.uid != _uid && await store.saveIdentity(at, identity)) await _markChanged(b.uid);
        await SessionBuilder(store, store, store, store, at).processPreKeyBundle(PreKeyBundle(
          b.registrationId,
          n,
          b.preKey?.keyId,
          b.preKey == null ? null : Curve.decodePoint(base64Decode(b.preKey!.publicKey), 0),
          b.signedPreKey.keyId,
          Curve.decodePoint(base64Decode(b.signedPreKey.publicKey), 0),
          base64Decode(b.signedPreKey.signature),
          identity,
        ));
        if (n == ocMainDevice) _hasKeys[b.uid] = (on: true, at: DateTime.now());
      } catch (e) {
        _log.warn('e2ee: keys of ${b.uid} not usable', e);
      }
    }
  }

  /// seal [plain] for one device (a box outside chats): type byte + Signal message, or null (no keys)
  Future<Uint8List?> _sealTo(OcAt at, Uint8List plain, {String? room}) async {
    if ((await _sessions([at], room: room)).isEmpty) return null;
    final m = await SessionCipher(store, store, store, store, ocAddress(at.uid, at.n)).encrypt(plain);
    return Uint8List.fromList([m.getType(), ...m.serialize()]);
  }

  /// [room]: the group it was sent in (its members need not be contacts)
  Future<Uint8List> _openFrom(OcAt from, int type, Uint8List data, {String? room}) async {
    final at = ocAddress(from.uid, from.n);
    if ((from.n != ocMainDevice || from.uid == _uid) && await store.getIdentity(at) == null) {
      await _learn([from.uid], room: room != null && (OcRoomIds.groupId(room) != null || room.startsWith('story:')) ? room : null, maxAge: Duration.zero);
    }
    final cipher = SessionCipher(store, store, store, store, at);
    if (type == CiphertextMessage.prekeyType) {
      final before = await store.getIdentity(at);
      final plain = await cipher.decrypt(PreKeySignalMessage(data));
      final after = await store.getIdentity(at);
      if (before != null && after != null && before.getFingerprint() != after.getFingerprint()) await _markChanged(from.uid);
      return plain;
    }
    return cipher.decryptFromSignal(SignalMessage.fromSerialized(data));
  }

  // ---- sending ----
  /// would a queued item for [pmTo] or [room] (`g:<id>`) be sealed? (else it goes plain)
  Future<bool> _wantsSeal({String? pmTo, String? room}) async {
    if (_uid == null) {
      if (locator<ChatService>().staff || (pmTo == null && (room == null || OcRoomIds.groupId(room) == null))) return false;
      // not started: whether it should be sealed isn't known, so it waits. It never goes plain because of that.
      throw const OcError(status: 0, message: 'e2ee: not started');
    }
    if (unapproved) throw OcError(status: 409, message: _t('e2ee.err.waiting'));   // (it waits)
    if (pmTo != null) return _ensureSession(pmTo);
    if (room != null && OcRoomIds.groupId(room) != null) return locator<ChatService>().groupOf(room)?.e2ee == true;
    return false;
  }

  /// is this chat sealed? (a private chat whose other side has keys; an encrypted group). For the banner.
  bool sealedChat(String appRoom) {
    final pm = OcRoomIds.pmUid(appRoom);
    if (pm != null) return _hasKeys[pm]?.on ?? false;
    return OcRoomIds.groupId(appRoom) != null && locator<ChatService>().groupOf(appRoom)?.e2ee == true;
  }

  /// learn whether [other] has keys (the banner of a private chat); makes the session
  Future<void> check(String other) async {
    if (_uid == null || _hasKeys[other]?.on == true) return;
    try {
      if (await _serial(() => _ensureSession(other))) _bump();
    } catch (e) {
      _log.warn('e2ee: keys of $other not checked', e);
    }
  }

  Future<ApiCipher> _seal({String? pmTo, String? room, required Uint8List plain}) async {
    if (pmTo != null) {
      if (!await _ensureSession(pmTo)) throw StateError('no keys for $pmTo');
      final to = <String, ApiCipherCopy>{};
      for (final d in await _sessions(_copiesFor(pmTo, await _learn([pmTo, _uid!])))) {
        final m = await SessionCipher(store, store, store, store, ocAddress(d.uid, d.n)).encrypt(plain);
        to['${d.uid}.${d.n}'] = ApiCipherCopy(t: m.getType() == CiphertextMessage.prekeyType ? ApiCipherCopyT.pre : ApiCipherCopyT.msg, b: base64Encode(m.serialize()));
      }
      // (last: [_learn] may have found a new identity of their main phone, and dropped the old session)
      if (!await _ensureSession(pmTo)) throw StateError('no keys for $pmTo');
      final m = await SessionCipher(store, store, store, store, ocAddress(pmTo)).encrypt(plain);
      return ApiCipher(t: m.getType() == CiphertextMessage.prekeyType ? ApiCipherT.pre : ApiCipherT.msg, b: base64Encode(m.serialize()), to: to);
    }
    final r = room!;
    await _shareSenderKey(r);
    final b = await GroupCipher(store, SenderKeyName(r, ocAddress(_uid!, _n))).encrypt(plain);
    return ApiCipher(t: ApiCipherT.skm, b: base64Encode(b));
  }

  /// who gets a copy of a private message beside [pmTo]'s main phone
  List<OcAt> _copiesFor(String pmTo, List<OcAt> all) => [for (final d in all) if (d.uid == _uid || (d.uid == pmTo && d.n != ocMainDevice)) d];

  /// what was sealed for each queued item, by its opId (since the app started)
  final _sealedAs = <String, ({String pmTo, ApiCipher cipher})>{};

  void _sealedFor(String opId, String? pmTo, ApiCipher c) {
    if (pmTo != null && c.to != null) _sealedAs[opId] = (pmTo: pmTo, cipher: c);
  }

  /// The server refused [q] (409): was it because someone has another device by now? Then its sealed form is dropped, and
  /// the next try seals it again, for all of them.
  Future<bool> sealAgain(OcQueued q) async {
    final was = _sealedAs.remove(q.opId);
    if (was == null) return false;
    final now = await _serial(() async => {for (final d in _copiesFor(was.pmTo, await _learn([was.pmTo, _uid!], maxAge: Duration.zero))) '${d.uid}.${d.n}'});
    if (now.length == was.cipher.to!.length && now.containsAll(was.cipher.to!.keys)) return false;
    await locator<SyncService>().outbox.patch(q.opId, {'sealed': null, 'again': ((q.payload['again'] as int?) ?? 0) + 1});
    return true;
  }

  /// the most a sealed message may be, in base64 (the server's CIPHER_MAX)
  static const cipherMost = 96 * 1024;

  /// A message from the send queue, sealed (or the sealed form kept from an earlier try); null: it goes plain.
  /// Its attachment is encrypted and uploaded first (`file`).
  Future<OcSealedSend?> sealQueued(OcQueued q, {OcWatch? watch}) async {
    final kept = q.payload['sealed'];
    // (one too big for the server, sealed by a version that put the whole photo in as its preview, is sealed again)
    final big = kept is Map && (((kept['cipher'] as Map?)?['b'] as String?)?.length ?? 0) > cipherMost;
    if (kept is Map && !big) {
      final k = OcSealedSend.fromJson(kept.cast<String, Object?>());
      _mine[_digest(k.cipher.b)] = k.envelope;
      _sealedFor(q.opId, q.payload['pmTo'] as String?, k.cipher);
      return k;
    }
    final pmTo = q.payload['pmTo'] as String?, room = q.payload['room'] as String?, again = big ? ((q.payload['again'] as int?) ?? 0) + 1 : q.payload['again'] as int?;
    if (!await _serial(() => _wantsSeal(pmTo: pmTo, room: room))) return null;
    final text = q.text ?? '';
    final fwd = q.payload['fwd'] == true, once = q.payload['once'] == true;
    OcEnvelope env;
    final answered = q.local.reply;
    final quote = answered == null ? null : (answered.toJson()..remove('id')..remove('by'));   // (which one and whose: the server's)
    String? fileId;
    switch (q.kind) {
      case OcOutboxKind.photo || OcOutboxKind.voice || OcOutboxKind.video || OcOutboxKind.doc:
        final bytes = q.file;
        if (bytes == null) throw StateError('no file kept for ${q.opId}');
        final enc = await OcFileCrypto.encryptAway(bytes);   // (a big file takes a while: not on the screen's time)
        final file = OcUpload(bytes: enc.data, filename: 'f.bin', contentType: 'application/octet-stream');
        final photo = q.kind == OcOutboxKind.photo, video = q.kind == OcOutboxKind.video, doc = q.kind == OcOutboxKind.doc;
        final up = await _api.file(
          file: watch == null ? file : OcWatchedUpload(file, watch),
          kind: photo ? 'image' : video ? 'video' : doc ? 'doc' : 'voice',
          sha256: enc.sha,
          pmTo: pmTo,
          room: pmTo == null ? room : null,
          opId: '${q.opId}-f${again ?? ''}',   // (sealed again: another key, so another file)
        );
        fileId = up.id;
        if (!once) await _keepFile(enc.sha, bytes);   // (mine: shown without downloading)
        final local = q.local;
        final f = OcSealedFile(
          url: up.url ?? '',
          key: enc.key,
          sha: enc.sha,
          thumb: once ? null : photo ? await OcPictures.preview(bytes) : video ? local.video?.thumb : null,
          w: photo ? local.image?.w : video ? local.video?.w : null,
          h: photo ? local.image?.h : video ? local.video?.h : null,
          dur: photo || doc ? null : ((q.payload['seconds'] as num?) ?? 0).toDouble(),
          peaks: photo || video || doc ? null : [for (final x in (q.payload['peaks'] as List? ?? const [])) (x as num).toDouble()],
          name: doc ? q.payload['name'] as String? : null,
          mime: doc ? q.payload['mime'] as String? : null,
          size: bytes.length,
        );
        // (a view-once photo: under its own name with its caption; my phone keeps neither the picture nor its key)
        env = once
            ? OcEnvelope(text: _t('once.update'), once: f, caption: text, quote: quote)
            : OcEnvelope(text: text, image: photo ? f : null, voice: photo || video || doc ? null : f, video: video ? f : null, doc: doc ? f : null, quote: quote, fwd: fwd);
      case OcOutboxKind.sticker:
        env = OcEnvelope(text: text, sticker: q.payload['sticker'] as String?, quote: quote, fwd: fwd);
      default:
        final poll = q.payload['poll'];
        env = OcEnvelope(
          text: text,
          preview: (q.payload['preview'] as Map?)?.cast<String, Object?>(),
          quote: quote,
          fwd: fwd,
          poll: poll is Map ? OcSealedPoll(options: (poll['options'] as List).cast<String>(), multi: poll['multi'] == true, key: base64Encode(OcFileCrypto.randomBytes(32))) : null,
          place: OcPlace.parse(q.payload['loc']),
          contact: (q.payload['contact'] as Map?)?['uid'] as String?,
          gif: OcGif.parse(q.payload['gif']),
        );
    }
    final cipher = await _serial(() => _seal(pmTo: pmTo, room: pmTo == null ? room : null, plain: env.encode()));
    final sealed = OcSealedSend(cipher: cipher, envelope: env.kept, fileId: fileId);
    _mine[_digest(cipher.b)] = env.kept;
    _sealedFor(q.opId, pmTo, cipher);
    await locator<SyncService>().outbox.patch(q.opId, {'sealed': sealed.toJson()});
    return sealed;
  }

  /// An edit of a sealed message of mine: the new text sealed (with the rest as it was), or null when the message
  /// isn't sealed.
  Future<ApiCipher?> sealEdit(OcQueued q) async {
    final kept = q.payload['sealed'];
    if (kept is Map) {
      final c = ApiCipher.fromJson((kept['cipher'] as Map).cast<String, Object?>());
      _sealedFor(q.opId, OcRoomIds.pmUid(q.payload['sealedTo'] as String? ?? ''), c);
      return c;
    }
    if (q.payload['sealedTo'] == null) return null;
    final id = q.payload['id'] as String, appRoom = q.payload['sealedTo'] as String;
    final was = _byId[id] ?? const OcEnvelope();
    final text = q.payload['text'] as String? ?? '', link = was.preview?['url'];
    final env = OcEnvelope(
      text: text,
      sticker: was.sticker,
      image: was.image,
      voice: was.voice,
      video: was.video,
      doc: was.doc,
      preview: link is String && OcLinks.holds(text, link) ? was.preview : null,   // (it goes with its link)
      quote: was.quote,
      fwd: was.fwd,
    );
    final pm = OcRoomIds.pmUid(appRoom);
    final cipher = await _serial(() => _seal(pmTo: pm, room: pm == null ? appRoom : null, plain: env.encode()));
    _sealedFor(q.opId, pm, cipher);
    await locator<SyncService>().outbox.patch(q.opId, {'sealed': {'cipher': cipher.toJson(), 'env': env.toJson()}});
    _mine[_digest(cipher.b)] = env;
    await rememberMine(id, OcSealedSend(cipher: cipher, envelope: env));
    return cipher;
  }

  /// my sealed messages on their way, by digest: the server's copy may come back before its id does
  final _mine = <String, OcEnvelope>{};
  static String _digest(String b) => OcFileCrypto.sha256Hex(utf8.encode(b)).substring(0, 24);

  /// what my sealed message says, kept (once the server gave its id)
  Future<void> rememberMine(String id, OcSealedSend s) => _keep(_keyOf(id, s.cipher.b), id, s.envelope);

  // ---- groups: my sender key ----
  final _members = <String, ({Set<String> uids, DateTime at})>{};

  Future<Set<String>> _membersOf(String room) async {
    final m = _members[room];
    if (m != null && DateTime.now().difference(m.at) < const Duration(minutes: 1)) return m.uids;
    final r = await _api.roomInfo(ApiRoomInfoInput(id: OcRoomIds.groupId(room)!));
    final uids = {for (final x in r.members) if (x.team != true && x.uid != _uid) x.uid};
    _members[room] = (uids: uids, at: DateTime.now());
    return uids;
  }

  /// someone joined or left [room] (an encrypted group): ask for its members again before the next message
  void membersChanged(String room) => _members.remove(room);

  /// the devices of the members of [room], and my others
  Future<List<OcAt>> _membersDevices(String room) async {
    try {
      return await _learn({...await _membersOf(room), _uid!}, room: room, maxAge: const Duration(minutes: 1));
    } on OcError catch (e) {
      if (!e.notAllowed) rethrow;
      membersChanged(room);   // (someone left a moment ago)
      return _learn({...await _membersOf(room), _uid!}, room: room, maxAge: const Duration(minutes: 1));
    }
  }

  Future<void> _shareSenderKey(String room) async {
    final me = SenderKeyName(room, ocAddress(_uid!, _n));
    final at = await _membersDevices(room);
    final want = {for (final d in at) '${d.uid}.${d.n}'};
    // (rows from before linked devices have no number: the main phone)
    var given = {for (final id in (await _repo.all('sent', prefix: '$room|')).keys) id.contains('.') ? id.substring(room.length + 1) : '${id.substring(room.length + 1)}.$ocMainDevice'};
    if (given.any((x) => !want.contains(x))) {
      // someone left, or a device is gone: a new key, so they can't read what comes next
      await store.removeSenderKey(me);
      await _repo.removeAll('sent', prefix: '$room|');
      given = {};
    }
    final dist = await GroupSessionBuilder(store).create(me);
    // (no session possible: no keys, an old app can't read here anyway)
    for (final d in await _sessions([for (final d in at) if (!given.contains('${d.uid}.${d.n}')) d], room: room)) {
      final box = await _sealTo(d, dist.serialize(), room: room);
      if (box == null) continue;
      try {
        await _api.inboxSend(ApiInboxSendInput(to: d.uid, n: d.n, kind: ApiInboxItemKind.senderkey, room: room, body: base64Encode(box)));
      } on OcError catch (e) {
        if (!e.gone) rethrow;
        _devices.remove(d.uid);   // (that device is no longer there)
        continue;
      }
      await _repo.put('sent', '$room|${d.uid}.${d.n}', const [1]);
    }
  }

  /// my sender keys go to these devices again before my next message
  Future<void> _unshare(bool Function(String uid, int n) those) async {
    for (final id in (await _repo.all('sent')).keys) {
      final who = id.substring(id.lastIndexOf('|') + 1).split('.');
      if (those(who.first, who.length > 1 ? int.parse(who[1]) : ocMainDevice)) await _repo.remove('sent', id);
    }
  }

  // ---- boxes (`inbox`) ----
  bool _inboxBusy = false, _inboxAgain = false;

  final _boxesOpened = <String>{};

  /// take the waiting boxes (a group's sender key), open them, acknowledge them; then messages waiting for a key
  Future<void> fetchInbox() async {
    if (_uid == null) return;
    if (_inboxBusy) {
      _inboxAgain = true;
      return;
    }
    _inboxBusy = true;
    var keys = false;
    try {
      do {
        _inboxAgain = false;
        for (var page = 0; page < 20; page++) {
          final r = await _api.inbox();
          if (r.items.isEmpty) break;
          final done = <String>[];
          for (final item in r.items) {
            try {
              final plain = await _serial(() => _openBox(item));
              keys |= item.kind == ApiInboxItemKind.senderkey;
              // (outside the turn: it may seal an answer)
              if (item.kind == ApiInboxItemKind.own && item.from == _uid) await _own(item.n ?? ocMainDevice, jsonDecode(utf8.decode(plain)) as Map<String, Object?>);
            } on OcError catch (e) {
              // (the server wasn't reached: a box not opened yet stays there; one that was opened can't be again)
              _log.warn('e2ee: box ${item.id} not taken', e);
              if (e.offline && !_boxesOpened.contains(item.id)) continue;
            } catch (e) {
              _log.warn('e2ee: box ${item.id} not opened', e);
            }
            done.add(item.id);
          }
          if (done.isNotEmpty) await _api.inboxAck(ApiInboxAckInput(ids: done));
          _boxesOpened.removeAll(done);
          if (!r.more || done.length < r.items.length) break;
        }
      } while (_inboxAgain);
    } catch (e) {
      _log.warn('e2ee: inbox not taken', e);
    } finally {
      _inboxBusy = false;
    }
    if (keys) _retryWaiting();
  }

  Future<Uint8List> _openBox(ApiInboxItem item) async {
    final raw = base64Decode(item.body);
    if (raw.length < 2) throw const FormatException('empty box');
    final from = (uid: item.from, n: item.n ?? ocMainDevice);
    final plain = await _openFrom(from, raw[0], raw.sublist(1), room: item.room);
    _boxesOpened.add(item.id);
    if (item.kind == ApiInboxItemKind.senderkey && item.room != null) {
      await GroupSessionBuilder(store).process(SenderKeyName(item.room!, ocAddress(from.uid, from.n)), SenderKeyDistributionMessageWrapper.fromSerialized(plain));
    }
    // the keys of an encrypted story, from its author (room "story:<id>")
    final room = item.room;
    if (item.kind == ApiInboxItemKind.story && room != null && room.startsWith('story:')) {
      await locator<StoryService>().keepKeys(room.substring(6), utf8.decode(plain));
    }
    return plain;
  }

  // ---- encrypted stories ----
  /// Encryption is on for me (a member, keys ready).
  bool get on => _uid != null;

  /// Send the keys of my encrypted story [storyId] to each of its [viewers], sealed for each of their devices (Signal),
  /// and to my own others. Someone without keys (an old app) gets nothing and won't see it. Answers how many got them.
  Future<int> sendStoryKeys(String storyId, List<String> viewers, String keys) async {
    final got = <String>{}, room = 'story:$storyId', plain = Uint8List.fromList(utf8.encode(keys));
    List<OcAt> at;
    try {
      at = await _serial(() => _learn({...viewers, _uid!}, room: room));
    } catch (e) {
      _log.warn('e2ee: devices for a story not known', e);
      at = [for (final u in viewers) (uid: u, n: ocMainDevice)];
    }
    for (final d in at) {
      try {
        final box = await _serial(() => _sealTo(d, plain, room: room));
        if (box == null) continue;
        await _api.inboxSend(ApiInboxSendInput(to: d.uid, n: d.n, kind: ApiInboxItemKind.story, room: room, body: base64Encode(box)));
        got.add(d.uid);
      } catch (e) {
        _log.warn('e2ee: story key not sent to ${d.uid}', e);
      }
    }
    return got.where((u) => u != _uid).length;
  }

  // ---- events ----
  void _onEvent(ApiStreamEvent e) {
    if (_uid == null) return;
    switch (e) {
      case ApiKeysLowEvent():
        unawaited(_serial(() => _upload(full: false)).catchError((Object err) => _log.warn('e2ee: pre-keys not added', err)));
      case ApiKeyChangedEvent():
        unawaited(keysChanged([e.uid]));
      case ApiDevicesChangedEvent():
        unawaited(devicesChanged([e.uid]));
      case ApiE2eeInboxEvent():
        unawaited(fetchInbox());
      default:
    }
  }

  void _onSync(OcSyncEvent e) {
    if (_uid == null || e is! OcPulled) return;
    final changed = e.page.keyChanged;
    if (changed != null && changed.isNotEmpty) unawaited(keysChanged(changed));
    final devices = e.page.devicesChanged;
    if (devices != null && devices.isNotEmpty) unawaited(devicesChanged(devices));
    if (e.page.inbox == true) unawaited(fetchInbox());
    if (_held.isNotEmpty) _retryHeld();
  }

  /// their identity changed (a new device): new session, their sender keys go, mine go to them again
  Future<void> keysChanged(List<String> uids) async {
    for (final u in uids) {
      if (u == _uid) continue;
      await _serial(() async {
        await _forgetSessions(u);
        if (await store.getIdentity(ocAddress(u)) != null) await _markChanged(u);
      });
    }
    _bump();
  }

  Future<void> _forgetSessions(String u) async {
    await store.deleteAllSessions(u);
    await store.removeSenderKeysOf(u);
    await store.forgetLinked(u);
    await _unshare((x, _) => x == u);
    _hasKeys.remove(u);
    _devices.remove(u);
  }

  // ---- security codes ----
  final _changedIds = <String>{};
  final _verified = <String, String>{};

  Future<void> _markChanged(String uid) async {
    _changedIds.add(uid);
    _verified.remove(uid);
    await _repo.put('changed', uid, const [1]);
    await _repo.remove('verified', uid);
  }

  /// "Ben's security code changed" (until the code is looked at)
  bool codeChanged(String uid) => _changedIds.contains(uid);

  /// the 60 digits both phones show for this chat (12 groups of 5); null: [other] has no keys yet
  Future<String?> securityCode(String other) async {
    final me = _uid;
    if (me == null) return null;
    return _serial(() async {
      var remote = await store.getIdentity(ocAddress(other));
      if (remote == null && await _ensureSession(other)) remote = await store.getIdentity(ocAddress(other));
      if (remote == null) return null;
      // (the main phones' identities: every device of both people shows the same code)
      final mine = linked ? await store.getIdentity(ocAddress(me)) : (await store.getIdentityKeyPair()).getPublicKey();
      if (mine == null) return null;
      final f = NumericFingerprintGenerator(5200).createFor(1, Uint8List.fromList(utf8.encode(me)), mine, Uint8List.fromList(utf8.encode(other)), remote);
      return f.displayableFingerprint.getDisplayText();
    });
  }

  /// the code was looked at: the "changed" line goes
  Future<void> seenCode(String other) async {
    if (_changedIds.remove(other)) _bump();
    await _repo.remove('changed', other);
  }

  /// compared with the other phone and marked (until their code changes)
  bool verified(String other) => _verified.containsKey(other);

  Future<void> setVerified(String other, bool on) async {
    if (on) {
      final id = await store.getIdentity(ocAddress(other));
      if (id == null) return;
      _verified[other] = id.getFingerprint();
      await _repo.put('verified', other, utf8.encode(_verified[other]!));
    } else {
      _verified.remove(other);
      await _repo.remove('verified', other);
    }
    _bump();
  }

  // ---- showing ----
  /// what sealed messages say, by `<id>:<digest>` (ok: the envelope; else this phone can't open it)
  final _plain = <String, OcEnvelope?>{};

  /// the newest envelope of each message (replies quote it, edits keep its attachment)
  final _byId = <String, OcEnvelope>{};
  bool _loaded = false;
  Future<void>? _loading;
  int _gen = 0;
  final _opened = StreamController<void>.broadcast(sync: true);

  /// something sealed was opened (or an attachment arrived): ChatService shows it again
  Stream<void> get opened => _opened.stream;

  void _bump() {
    _gen++;
    _opened.add(null);
  }

  // ---- messages gone for good ----
  /// ids erased since the app started
  final _erased = <String>{};
  StreamSubscription<OcErased>? _erasedSub;

  /// forget what is erased from the phone's database, from now on
  void watch() => _erasedSub ??= locator<OcDatabase>().erased.stream.listen(_forget);

  void _forget(OcErased e) {
    _erased.addAll(e.ids);
    _plain.removeWhere((k, _) => e.ids.contains(k.substring(0, k.lastIndexOf(':'))));
    _waiting.removeWhere((_, m) => e.ids.contains(m.id));
    for (final id in e.ids) {
      _byId.remove(id);
      _onceBytes.remove(id);
    }
    e.files.forEach(_unopened.remove);
    for (final sha in e.files.where(_freed.remove).toList()) {
      unawaited(_repo.remove('freed', sha));
    }
    if (e.files.isNotEmpty) unawaited(_deleteFiles(e.files));
    _bump();
  }

  Future<void> _deleteFiles(Set<String> files) async {
    try {
      final dir = _dir ??= await mediaDir();
      for (final sha in files) {
        final f = File('${dir.path}/$sha');
        if (f.existsSync()) await f.delete();
      }
    } catch (e) {
      _log.warn('e2ee: files of erased messages not deleted', e);
    }
  }

  // ---- files that left the phone to free its space (SpaceService) ----
  /// they come back on a tap only, not when the chat shows them
  final _freed = <String>{};

  /// the file of [url] (`sealed:<digest>`) was removed to free space: it waits for a tap
  bool freed(String url) => _freed.contains(_shaOf(url));

  /// the digest in an address of an encrypted file (`sealed:<digest>`, or its file here, which is named by it)
  static String? _shaOf(String url) => url.startsWith('sealed:') ? url.substring(7) : url.startsWith('file:') ? url.split('/').last : null;

  /// the file of [url] when it is on the phone now (`file:`), whatever the address said when it was made
  String? openedFile(String url) {
    final sha = _shaOf(url), dir = _dir;
    if (sha == null || sha.isEmpty || dir == null) return null;
    final f = File('${dir.path}/$sha');
    return f.existsSync() ? f.uri.toString() : null;
  }

  Future<void> free(Set<String> files) async {
    if (files.isEmpty) return;
    await _ensureLoaded();
    for (final sha in files) {
      _freed.add(sha);
      await _repo.put('freed', sha, const [1]);
    }
    await _deleteFiles(files);
    _bump();
  }

  /// signed out, or someone else signed in: nothing that was opened here stays (stories too)
  Future<void> forgetFiles() async {
    try {
      final dir = await mediaDir();
      if (!dir.existsSync()) return;
      for (final f in dir.listSync(followLinks: false)) {
        await f.delete(recursive: true);
      }
    } catch (e) {
      _log.warn('e2ee: opened files not deleted', e);
    }
  }

  // ---- view once ----
  /// opened here, but the server hasn't confirmed it yet: the photo stays in memory only, for the next try
  final _onceBytes = <String, Uint8List>{};
  final _onceRunning = <String, Future<OcOncePhoto>>{};

  /// can this phone still open the view-once photo [m]? (its key is here)
  bool holdsOnce(ApiMessage m) => m.cipher != null && (_plain[_key(m)]?.once?.key.isNotEmpty ?? false);

  /// Open a view-once photo, the only time it can be: brought and decrypted in memory, then the server is told (it
  /// deletes the file once everyone opened it), then its key is thrown away here. Never written to the phone. Throws
  /// [OcError] with the reason in words; when only the server's answer was lost, it can be tried again.
  Future<OcOncePhoto> openOnce(ApiMessage m) => _onceRunning[m.id] ??= _openOnce(m).whenComplete(() {
        _onceRunning.remove(m.id);   // (not returned: it would wait for itself)
      });

  Future<OcOncePhoto> _openOnce(ApiMessage m) async {
    // (no sealed bytes: mine, or over on the server)
    final key = m.cipher == null ? '' : _key(m), env = _plain[key], f = env?.once;
    if (env == null || f == null || f.key.isEmpty) throw OcError(status: 410, message: _t('once.err.opened'));
    var bytes = _onceBytes[m.id];
    if (bytes == null) {
      final watch = locator<TransferService>().begin(m.id);
      try {
        final api = locator<ApiService>();
        bytes = await OcFileCrypto.openAway(await api.download(api.fileUrl(f.url), watch: watch), key: f.key, sha: f.sha);
      } catch (e) {
        _log.warn('e2ee: view-once photo not brought', e);
        throw OcError(status: 0, message: _t('once.err.load'));
      } finally {
        locator<TransferService>().end(m.id, watch);
      }
      _onceBytes[m.id] = bytes;
    }
    try {
      // (always the same operation id: when the first answer was lost, the server repeats it)
      await _api.onceOpen(ApiOnceOpenInput(id: m.id, opId: 'once-${m.id}'));
    } on OcError catch (e) {
      if (e.status != 403 && e.status != 404 && e.status != 410) throw OcError(status: e.status, message: _t('once.err.load'));
      await _spend(key, m, env);
      throw OcError(status: 410, message: e.message ?? _t('once.err.opened'));
    }
    await _spend(key, m, env);
    return (bytes: bytes, caption: env.caption);
  }

  Future<void> _spend(String key, ApiMessage m, OcEnvelope env) async {
    _onceBytes.remove(m.id);
    await _keep(key, m.id, env.kept, exp: m.exp);
  }

  Future<void> _ensureLoaded() => _loading ??= () async {
        try {
          watch();
          for (final r in await _repo.plains()) {
            final env = r.state == 'ok' ? OcEnvelope.fromJson(jsonDecode(r.json) as Map<String, Object?>) : null;
            _plain[r.key] = env;
            if (env != null) _byId[r.id] = env;
          }
          _n = int.tryParse(await _repo.text('n') ?? '') ?? ocMainDevice;
          _unapproved = await _repo.text('unapproved') == '1';
          _others = {for (final x in (await _repo.text('others') ?? '').split(',')) ?int.tryParse(x)};
          _changedIds.addAll((await _repo.all('changed')).keys);
          _freed.addAll((await _repo.all('freed')).keys);
          (await _repo.all('verified')).forEach((k, v) => _verified[k] = utf8.decode(v));
          _dir = await mediaDir();
        } catch (e) {
          _log.warn('e2ee: kept messages not read', e);
        }
        _loaded = true;
        _bump();
      }();

  /// Messages opened elsewhere come in (a restored backup): [write] keeps them, then they are read again. In turn with
  /// the opening of messages, so one that failed here just before can't overwrite the restored one.
  Future<void> takeIn(Future<void> Function() write) => _serial(() async {
        await write();
        _loading = null;
        await _ensureLoaded();
      });

  static String _keyOf(String id, String b) => '$id:${_digest(b)}';
  final _keys = Expando<String>();
  String _key(ApiMessage m) => _keys[m] ??= _keyOf(m.id, m.cipher!.b);

  /// [exp]: when the message disappears, kept with what it says (MessageRepository.expired)
  Future<void> _keep(String key, String id, OcEnvelope? env, {int? exp}) async {
    if (_erased.contains(id)) return;   // (gone while it was being opened)
    _plain[key] = env;
    if (env != null) {
      _byId[id] = env;
      _asked.remove(key);
    }
    await _repo.putPlain(key: key, id: id, ok: env != null, json: env == null ? '{}' : jsonEncode({...env.toJson(), 'exp': ?exp}));
    _bump();
    // (my other device asked for it before it was open here)
    if (_owed.remove(key) case final to? when to.isNotEmpty) {
      for (final n in to) {
        unawaited((env == null ? tellMine({'k': 'none', 'keys': [key]}, to: n) : _sendCopies(n, [key])).catchError((Object e) => _log.warn('e2ee: not answered', e)));
      }
    }
  }

  /// What [m] says is known here: null while it is being opened, false when it can't be opened on this phone.
  bool? isOpen(ApiMessage m) {
    if (m.cipher == null) return true;
    if (!_loaded) return null;
    if (_erased.contains(m.id)) return false;
    final key = _key(m);
    return _plain.containsKey(key) ? _plain[key] != null : null;
  }

  /// tried here, and not opened at once: its key, or the device that knows it, has to come first
  final _late = <String>{};

  /// Why [m] has nothing to show on this phone (null: it is open, or was never sealed).
  OcUnopened? unopened(ApiMessage m) {
    if (m.cipher == null) return null;
    if (!_loaded) return OcUnopened.opening;
    if (_erased.contains(m.id)) return OcUnopened.never;   // (gone: its bytes open only once, so it is never tried again)
    final key = _key(m);
    if (_plain.containsKey(key)) return _plain[key] == null ? OcUnopened.never : null;
    if (m.id.startsWith('local-') || _mine.containsKey(_digest(m.cipher!.b))) return null;
    // (mine, sealed here, and I have no other device that could still know it)
    if (_uid == null || (m.by == _uid && (m.cipher!.n ?? ocMainDevice) == _n && _others.isEmpty)) return OcUnopened.never;
    return _late.contains(key) ? OcUnopened.waiting : OcUnopened.opening;
  }

  final _shown = Expando<(int, ApiMessage)>();

  /// The message as the screens show it: a sealed one with what it says (or a line while it opens / when it
  /// can't be opened here), its attachment from the phone once decrypted; a quote of a sealed message with its text.
  /// Other messages come back as they are.
  ApiMessage show(ApiMessage m) {
    final c = m.cipher, reply = m.reply;
    if (c == null && (reply == null || reply.text.isNotEmpty || !_byId.containsKey(reply.id))) return m;
    final cached = _shown[m];
    if (cached != null && cached.$1 == _gen) return cached.$2;
    final out = c == null ? _withQuote(m, m.toJson()) : _open(m);
    _shown[m] = (_gen, out);
    return out;
  }

  ApiMessage _open(ApiMessage m) {
    if (!_loaded) unawaited(_ensureLoaded());
    final key = _key(m);
    switch (unopened(m)) {
      case OcUnopened.never:
        return _line(m, 'e2ee.cantRead');
      case null:
        final env = _plain[key] ?? _mine[_digest(m.cipher!.b)];
        return env == null ? m : _withEnvelope(m, env);   // (none: mine on its way, it has its words)
      case OcUnopened.opening || OcUnopened.waiting:
        if (_loaded && !_waiting.containsKey(key) && !_asked.containsKey(key) && !_held.containsKey(key)) _enqueue(key, m);
        return _line(m, 'e2ee.waiting');
    }
  }

  ApiMessage _line(ApiMessage m, String key) => ApiMessage.fromJson({...m.toJson(), 'text': _t(key)}..remove('once')..remove('poll')..remove('loc')..remove('contact')..remove('gif'));

  // ---- polls ----
  /// votes already opened: a vote is opened once, a poll is drawn often
  final _votes = <String, String?>{};

  Map<String, String> _openVotes(ApiMessage m, OcSealedPoll poll) {
    if (_votes.length > 5000) _votes.clear();
    return {
      for (final e in (m.poll?.votes ?? const <String, String>{}).entries)
        e.key: ?_votes.putIfAbsent('${m.id}|${e.key}|${e.value}', () => poll.open(m.id, e.key, e.value)),
    };
  }

  /// My vote in a sealed poll [m] (as the server has it), sealed for the others; null: this phone can't read that poll.
  String? sealVote(ApiMessage m, String choice) => _uid == null || m.cipher == null ? null : (_plain[_key(m)] ?? _mine[_digest(m.cipher!.b)])?.poll?.seal(m.id, _uid!, choice);

  ApiMessage _withEnvelope(ApiMessage m, OcEnvelope env) {
    final j = m.toJson();
    if (env.once != null) {
      // (nothing of the photo: it is asked for with [openOnce])
      j['text'] = '';
      j['once'] = m.once?.toJson() ?? {'by': const <String>[]};
      return _withQuote(m, j, env.quote);
    }
    // (my edit on its way shows its text at once: the server's sealed copies have no text)
    if (m.text.isEmpty) j['text'] = env.text;
    if (env.sticker != null) j['sticker'] = env.sticker;
    if (env.fwd) j['fwd'] = true;
    if (env.poll case final poll?) {
      j['poll'] = {'options': poll.options, if (poll.multi) 'multi': true, 'votes': _openVotes(m, poll)};
    } else {
      j.remove('poll');
    }
    j['loc'] = env.place?.toJson();
    j['contact'] = env.contact == null ? null : {'uid': env.contact};
    j['gif'] = env.gif?.toJson();
    if (env.preview?['url'] is String) j['preview'] = env.preview;
    final img = env.image, voice = env.voice, video = env.video, doc = env.doc;
    // (`sealed:` until it is on the phone: MessageFilesService downloads it, by itself or on a tap, as the data settings say)
    if (img != null) j['image'] = {'url': _lazyUrl(img), 'w': img.w ?? 0, 'h': img.h ?? 0, if (img.thumb != null) 'thumb': img.thumb, if (img.size != null) 'size': img.size};
    if (voice != null) j['voice'] = {'url': _lazyUrl(voice), 'dur': voice.dur ?? 0, 'peaks': [for (final p in voice.peaks ?? const <double>[]) p.round()]};
    if (video != null) j['video'] = {'url': _lazyUrl(video), 'dur': video.dur ?? 0, 'w': video.w ?? 0, 'h': video.h ?? 0, if (video.thumb != null) 'thumb': video.thumb, if (video.size != null) 'size': video.size, 'sha256': video.sha};
    if (doc != null) j['doc'] = {'url': _lazyUrl(doc), 'name': doc.name ?? '', 'mime': doc.mime ?? 'application/octet-stream', if (doc.size != null) 'size': doc.size, 'sha256': doc.sha};
    return _withQuote(m, j, env.quote);
  }

  /// The quote of a sealed message: from that message when this phone opened it, else as the sender's phone sent it
  /// ([sent]). The server knows neither.
  ApiMessage _withQuote(ApiMessage m, Map<String, Object?> j, [Map<String, Object?>? sent]) {
    final reply = m.reply;
    if (reply == null || reply.text.isNotEmpty) return ApiMessage.fromJson(j);
    final env = _byId[reply.id];
    if (env != null) {
      final once = env.once != null;
      final file = env.image ?? env.video ?? env.voice ?? env.doc;
      final kind = once || env.image != null ? 'photo' : env.video != null ? 'video' : env.voice != null ? 'voice' : env.doc != null ? 'doc' : null;
      j['reply'] = {
        ...reply.toJson(),
        'text': once ? '' : env.text.isNotEmpty ? env.text : env.doc != null ? (env.doc!.name ?? '') : env.sticker != null ? _t('chat.sticker') : '',
        'kind': ?kind,
        'thumb': ?file?.thumb,
        'dur': ?file?.dur,
      };
    } else if (sent != null) {
      final text = sent['text'], thumb = sent['thumb'], dur = sent['dur'];
      j['reply'] = {
        ...reply.toJson(),
        if (text is String) 'text': text,
        if (ApiReplyRefKind.values.any((k) => k.wire == sent['kind'])) 'kind': sent['kind'],
        if (thumb is String) 'thumb': thumb,
        if (dur is num) 'dur': dur,
      };
    }
    return ApiMessage.fromJson(j);
  }

  // ---- opening, in order ----
  final _pending = <String>{};

  /// group messages waiting for their sender's key (it comes in a box): tried again after the next boxes
  final _waiting = <String, ApiMessage>{};

  void _enqueue(String key, ApiMessage m) {
    if (!_pending.add(key)) return;
    unawaited(_serial(() => _openOne(key, m)).whenComplete(() {
      _pending.remove(key);
      if (!_plain.containsKey(key) && !_erased.contains(m.id) && _late.add(key)) _bump();
    }));
  }

  Future<void> _openOne(String key, ApiMessage m) async {
    if (_plain.containsKey(key) || _erased.contains(m.id) || ocExpired(m)) return;
    final c = m.cipher!, by = m.by;
    try {
      if (by == null) throw const FormatException('no sender');
      final from = (uid: by, n: c.n ?? ocMainDevice);
      final copy = c.t == ApiCipherT.skm ? null : c.to?['$_uid.$_n'];
      // not sealed for this device: mine from here, from before it was linked, or by an app that doesn't know linked ones
      if (from == (uid: _uid!, n: _n) || (c.t != ApiCipherT.skm && copy == null && (linked || by == _uid))) return await _askFor(key, m);
      final data = base64Decode(copy?.b ?? c.b);
      final Uint8List plain;
      switch (copy == null ? c.t : copy.t == ApiCipherCopyT.pre ? ApiCipherT.pre : ApiCipherT.msg) {
        case ApiCipherT.pre:
          plain = await _openFrom(from, CiphertextMessage.prekeyType, data, room: m.room);
        case ApiCipherT.msg:
          plain = await _openFrom(from, CiphertextMessage.whisperType, data, room: m.room);
        case ApiCipherT.skm:
          final name = SenderKeyName(m.room, ocAddress(from.uid, from.n));
          if (!await store.hasSenderKey(name)) {
            _waiting[key] = m;
            unawaited(fetchInbox());
            if (_others.isNotEmpty) await _askFor(key, m);   // (its key may never come to this device)
            return;
          }
          plain = await GroupCipher(store, name).decrypt(data);
        case ApiCipherT.unknown:
          throw const FormatException('unknown kind');
      }
      _waiting.remove(key);
      await _keep(key, m.id, OcEnvelope.decode(plain), exp: m.exp);
    } on InvalidMessageException catch (e) {
      // a group key I don't have yet (rotated): wait for its box once
      if (c.t == ApiCipherT.skm && !_waiting.containsKey(key)) {
        _waiting[key] = m;
        unawaited(fetchInbox());
        if (_others.isNotEmpty) await _askFor(key, m);
        return;
      }
      await _notOpened(key, m, e);
    } on OcError catch (e) {
      if (!e.offline && e.status < 500) return _notOpened(key, m, e);
      _held[key] = m;   // (whose device it is couldn't be asked: later)
    } catch (e) {
      await _notOpened(key, m, e);
    }
  }

  Future<void> _notOpened(String key, ApiMessage m, Object e) async {
    _log.warn('e2ee: ${m.id} not opened', e);
    _waiting.remove(key);
    // (asked already: the answer decides, unless none is coming)
    if (_asked.containsKey(key)) return;
    await _askFor(key, m);
  }

  void _retryWaiting() {
    final list = Map.of(_waiting);
    for (final e in list.entries) {
      _pending.remove(e.key);
      _enqueueRetry(e.key, e.value);
    }
  }

  void _enqueueRetry(String key, ApiMessage m) {
    if (!_pending.add(key)) return;
    unawaited(_serial(() async {
      final waited = _waiting.remove(key);
      if (waited == null) return;
      final name = SenderKeyName(m.room, ocAddress(m.by ?? '', m.cipher?.n ?? ocMainDevice));
      if (!await store.hasSenderKey(name)) {
        _waiting[key] = m;   // (still no key: the next box)
        return;
      }
      _waiting[key] = m;   // (one more try after this: a failure then is final)
      await _openOne(key, m);
    }).whenComplete(() => _pending.remove(key)));
  }

  // ---- attachments ----
  Directory? _dir;

  /// the sealed files that wait to be opened (by their digest)
  final _unopened = <String, OcSealedFile>{};

  /// where a sealed file is: its path on the phone when it is here, else `sealed:<digest>` (open it to download it)
  String _lazyUrl(OcSealedFile f) {
    final dir = _dir;
    if (dir != null && f.sha.isNotEmpty && File('${dir.path}/${f.sha}').existsSync()) return File('${dir.path}/${f.sha}').uri.toString();
    _unopened[f.sha] = f;
    return 'sealed:${f.sha}';
  }

  /// download, check and decrypt a sealed file that was left for now; the file's address once it is here (null: it
  /// failed)
  Future<String?> openSealed(String sealedUrl, {OcWatch? watch}) async {
    final sha = _shaOf(sealedUrl);
    final f = sha == null ? null : _unopened[sha];
    if (f == null) return null;
    await _fetch(f, watch);
    if (watch?.isStopped ?? false) throw const OcStopped();
    final dir = _dir;
    final file = dir == null ? null : File('${dir.path}/${f.sha}');
    return file != null && file.existsSync() ? file.uri.toString() : null;
  }

  Future<void> _keepFile(String sha, List<int> bytes) async {
    final dir = _dir ??= await mediaDir();
    await dir.create(recursive: true);
    await File('${dir.path}/$sha').writeAsBytes(bytes, flush: true);
    if (_freed.remove(sha)) await _repo.remove('freed', sha);
  }

  Future<void> _fetch(OcSealedFile f, [OcWatch? watch]) async {
    try {
      final api = locator<ApiService>();
      await _keepFile(f.sha, await OcFileCrypto.openAway(await api.download(api.fileUrl(f.url), watch: watch), key: f.key, sha: f.sha));
      _bump();
    } on OcStopped {
      // (I stopped it)
    } catch (e) {
      _log.warn('e2ee: attachment not opened', e);
    }
  }

  /// the bytes of an opened attachment (forwarding it: sealed again for each chat)
  Future<Uint8List?> fileBytes(String url) async {
    if (!url.startsWith('file:')) return null;
    final f = File.fromUri(Uri.parse(url));
    return f.existsSync() ? f.readAsBytes() : null;
  }
}
