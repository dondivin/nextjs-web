import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';
// ignore: implementation_imports
import 'package:libsignal_protocol_dart/src/invalid_message_exception.dart';
import 'package:path_provider/path_provider.dart';

import '../app/app.locator.dart';
import '../models/chat_room.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'db/oc_repositories.dart';
import 'e2ee/oc_sealed.dart';
import 'e2ee/oc_signal_store.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'story_service.dart';
import 'sync_service.dart';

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
class E2eeService {
  final _log = locator<LoggerService>();
  late final _repo = E2eeRepository();
  late final store = OcSignalStore(_repo);
  OcApi get _api => locator<ApiService>().api;
  String _t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);

  /// where opened attachments go (tests: a temporary folder)
  static Future<Directory> Function() mediaDir = () async => Directory('${(await getApplicationSupportDirectory()).path}/e2ee-media');

  /// one-time pre-keys per upload
  static const preKeyBatch = 100;

  String? _uid;
  StreamSubscription<ApiStreamEvent>? _live;
  StreamSubscription<OcSyncEvent>? _syncSub;
  Future<void>? _starting;

  /// the signed-in member (null: signed out, or a team account: no encryption)
  String? get uid => _uid;

  /// completes once the current [start] (key check + inbox) finishes
  Future<void> get ready => _starting ?? Future.value();

  // ---- start / stop ----
  /// After a `hello` from the server: keys ready, waiting boxes opened. Team accounts don't use encryption.
  Future<void> start({required String uid, required bool staff}) {
    if (staff) return Future.value();
    if (_uid != uid) {
      _reset();
      _uid = uid;
    }
    _live ??= locator<LiveService>().events.listen(_onEvent);
    _syncSub ??= locator<SyncService>().events.listen(_onSync);
    final f = () async {
      await _ensureLoaded();
      try {
        await _serial(_ensureKeys);
        await fetchInbox();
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
    await _api.keysUpload(ApiKeysUploadInput(
      identityKey: full ? base64Encode((await store.getIdentityKeyPair()).getPublicKey().serialize()) : null,
      registrationId: full ? await store.getLocalRegistrationId() : null,
      signedPreKey: spk,
      preKeys: [for (final k in keys) ApiKeysUploadInputPreKeysItem(keyId: k.id, publicKey: k.pub)],
    ));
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
        final changed = await store.saveIdentity(ocAddress(b.uid), identity);
        if (changed) await _markChanged(b.uid);
        await SessionBuilder(store, store, store, store, ocAddress(b.uid)).processPreKeyBundle(PreKeyBundle(
          b.registrationId,
          ocSignalDevice,
          b.preKey?.keyId,
          b.preKey == null ? null : Curve.decodePoint(base64Decode(b.preKey!.publicKey), 0),
          b.signedPreKey.keyId,
          Curve.decodePoint(base64Decode(b.signedPreKey.publicKey), 0),
          base64Decode(b.signedPreKey.signature),
          identity,
        ));
        _hasKeys[b.uid] = (on: true, at: DateTime.now());
      } catch (e) {
        _log.warn('e2ee: keys of ${b.uid} not usable', e);
      }
    }
  }

  /// seal [plain] for [other] alone (a box outside chats): type byte + Signal message, or null (no keys)
  Future<Uint8List?> _sealTo(String other, Uint8List plain, {String? room}) async {
    if (!await _ensureSession(other, room: room)) return null;
    final m = await SessionCipher(store, store, store, store, ocAddress(other)).encrypt(plain);
    return Uint8List.fromList([m.getType(), ...m.serialize()]);
  }

  Future<Uint8List> _openFrom(String from, int type, Uint8List data) async {
    final cipher = SessionCipher(store, store, store, store, ocAddress(from));
    if (type == CiphertextMessage.prekeyType) {
      final before = await store.getIdentity(ocAddress(from));
      final plain = await cipher.decrypt(PreKeySignalMessage(data));
      final after = await store.getIdentity(ocAddress(from));
      if (before != null && after != null && before.getFingerprint() != after.getFingerprint()) await _markChanged(from);
      return plain;
    }
    return cipher.decryptFromSignal(SignalMessage.fromSerialized(data));
  }

  // ---- sending ----
  /// would a queued item for [pmTo] or [room] (`g:<id>`) be sealed? (else it goes plain)
  Future<bool> _wantsSeal({String? pmTo, String? room}) async {
    if (_uid == null) return false;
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
      final m = await SessionCipher(store, store, store, store, ocAddress(pmTo)).encrypt(plain);
      return ApiCipher(t: m.getType() == CiphertextMessage.prekeyType ? ApiCipherT.pre : ApiCipherT.msg, b: base64Encode(m.serialize()));
    }
    final r = room!;
    await _shareSenderKey(r);
    final b = await GroupCipher(store, SenderKeyName(r, ocAddress(_uid!))).encrypt(plain);
    return ApiCipher(t: ApiCipherT.skm, b: base64Encode(b));
  }

  /// A message from the send queue, sealed (or the sealed form kept from an earlier try); null: it goes plain.
  /// Its attachment is encrypted and uploaded first (`file`).
  Future<OcSealedSend?> sealQueued(OcQueued q) async {
    final kept = q.payload['sealed'];
    if (kept is Map) {
      final k = OcSealedSend.fromJson(kept.cast<String, Object?>());
      _mine[_digest(k.cipher.b)] = k.envelope;
      return k;
    }
    final pmTo = q.payload['pmTo'] as String?, room = q.payload['room'] as String?;
    if (!await _serial(() => _wantsSeal(pmTo: pmTo, room: room))) return null;
    final text = q.text ?? '';
    final fwd = q.payload['fwd'] == true;
    OcEnvelope env;
    String? fileId;
    switch (q.kind) {
      case OcOutboxKind.photo || OcOutboxKind.voice || OcOutboxKind.video || OcOutboxKind.doc:
        final bytes = q.file;
        if (bytes == null) throw StateError('no file kept for ${q.opId}');
        final enc = OcFileCrypto.encrypt(bytes);
        final photo = q.kind == OcOutboxKind.photo, video = q.kind == OcOutboxKind.video, doc = q.kind == OcOutboxKind.doc;
        final up = await _api.file(
          file: OcUpload(bytes: enc.data, filename: 'f.bin', contentType: 'application/octet-stream'),
          kind: photo ? 'image' : video ? 'video' : doc ? 'doc' : 'voice',
          sha256: enc.sha,
          pmTo: pmTo,
          room: pmTo == null ? room : null,
          opId: '${q.opId}-f',
        );
        fileId = up.id;
        await _keepFile(enc.sha, bytes);   // (mine: shown without downloading)
        final local = q.local;
        final f = OcSealedFile(
          url: up.url ?? '',
          key: enc.key,
          sha: enc.sha,
          thumb: photo ? local.image?.thumb : video ? local.video?.thumb : null,
          w: photo ? local.image?.w : video ? local.video?.w : null,
          h: photo ? local.image?.h : video ? local.video?.h : null,
          dur: photo || doc ? null : ((q.payload['seconds'] as num?) ?? 0).toDouble(),
          peaks: photo || video || doc ? null : [for (final x in (q.payload['peaks'] as List? ?? const [])) (x as num).toDouble()],
          name: doc ? q.payload['name'] as String? : null,
          mime: doc ? q.payload['mime'] as String? : null,
          size: bytes.length,
        );
        env = OcEnvelope(text: text, image: photo ? f : null, voice: photo || video || doc ? null : f, video: video ? f : null, doc: doc ? f : null, fwd: fwd);
      case OcOutboxKind.sticker:
        env = OcEnvelope(text: text, sticker: q.payload['sticker'] as String?, fwd: fwd);
      default:
        env = OcEnvelope(text: text, fwd: fwd);
    }
    final cipher = await _serial(() => _seal(pmTo: pmTo, room: pmTo == null ? room : null, plain: env.encode()));
    final sealed = OcSealedSend(cipher: cipher, envelope: env, fileId: fileId);
    _mine[_digest(cipher.b)] = env;
    await locator<SyncService>().outbox.patch(q.opId, {'sealed': sealed.toJson()});
    return sealed;
  }

  /// An edit of a sealed message of mine: the new text sealed (with the rest as it was), or null when the message
  /// isn't sealed.
  Future<ApiCipher?> sealEdit(OcQueued q) async {
    final kept = q.payload['sealed'];
    if (kept is Map) return ApiCipher.fromJson((kept['cipher'] as Map).cast<String, Object?>());
    if (q.payload['sealedTo'] == null) return null;
    final id = q.payload['id'] as String, appRoom = q.payload['sealedTo'] as String;
    final was = _byId[id] ?? const OcEnvelope();
    final env = OcEnvelope(text: q.payload['text'] as String? ?? '', sticker: was.sticker, image: was.image, voice: was.voice, video: was.video, doc: was.doc, fwd: was.fwd);
    final pm = OcRoomIds.pmUid(appRoom);
    final cipher = await _serial(() => _seal(pmTo: pm, room: pm == null ? appRoom : null, plain: env.encode()));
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

  Future<void> _shareSenderKey(String room) async {
    final me = SenderKeyName(room, ocAddress(_uid!));
    final members = await _membersOf(room);
    var given = {for (final id in (await _repo.all('sent', prefix: '$room|')).keys) id.substring(room.length + 1)};
    if (given.any((u) => !members.contains(u))) {
      // someone left: a new key, so they can't read what comes next
      await store.removeSenderKey(me);
      await _repo.removeAll('sent', prefix: '$room|');
      given = {};
    }
    final dist = await GroupSessionBuilder(store).create(me);
    final need = members.difference(given).toList();
    // sessions for those I have none with (50 per call)
    final without = <String>[];
    for (final u in need) {
      if (!await store.containsSession(ocAddress(u))) without.add(u);
    }
    for (var i = 0; i < without.length; i += 50) {
      final r = await _api.keysGet(ApiKeysGetInput(uids: without.sublist(i, (i + 50).clamp(0, without.length)), room: room));
      await _useBundles(r.bundles);
    }
    for (final u in need) {
      if (!await store.containsSession(ocAddress(u))) continue;   // (no keys: an old app can't read here anyway)
      final box = await _sealTo(u, dist.serialize(), room: room);
      if (box == null) continue;
      await _api.inboxSend(ApiInboxSendInput(to: u, kind: ApiInboxItemKind.senderkey, room: room, body: base64Encode(box)));
      await _repo.put('sent', '$room|$u', const [1]);
    }
  }

  // ---- boxes (`inbox`) ----
  bool _inboxBusy = false, _inboxAgain = false;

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
          for (final item in r.items) {
            try {
              await _serial(() => _openBox(item));
              keys |= item.kind == ApiInboxItemKind.senderkey;
            } catch (e) {
              _log.warn('e2ee: box ${item.id} not opened', e);
            }
          }
          await _api.inboxAck(ApiInboxAckInput(ids: [for (final i in r.items) i.id]));
          if (!r.more) break;
        }
      } while (_inboxAgain);
    } catch (e) {
      _log.warn('e2ee: inbox not taken', e);
    } finally {
      _inboxBusy = false;
    }
    if (keys) _retryWaiting();
  }

  Future<void> _openBox(ApiInboxItem item) async {
    final raw = base64Decode(item.body);
    if (raw.length < 2) throw const FormatException('empty box');
    final plain = await _openFrom(item.from, raw[0], raw.sublist(1));
    if (item.kind == ApiInboxItemKind.senderkey && item.room != null) {
      await GroupSessionBuilder(store).process(SenderKeyName(item.room!, ocAddress(item.from)), SenderKeyDistributionMessageWrapper.fromSerialized(plain));
    }
    // the keys of an encrypted story, from its author (room "story:<id>")
    final room = item.room;
    if (item.kind == ApiInboxItemKind.story && room != null && room.startsWith('story:')) {
      await locator<StoryService>().keepKeys(room.substring(6), utf8.decode(plain));
    }
  }

  // ---- encrypted stories ----
  /// Encryption is on for me (a member, keys ready).
  bool get on => _uid != null;

  /// Send the keys of my encrypted story [storyId] to each of its [viewers], sealed for each one (Signal). Someone
  /// without keys (an old app) gets nothing and won't see it. Answers how many got them.
  Future<int> sendStoryKeys(String storyId, List<String> viewers, String keys) async {
    var sent = 0;
    final plain = Uint8List.fromList(utf8.encode(keys));
    for (final u in viewers) {
      try {
        final box = await _serial(() => _sealTo(u, plain, room: 'story:$storyId'));
        if (box == null) continue;
        await _api.inboxSend(ApiInboxSendInput(to: u, kind: ApiInboxItemKind.story, room: 'story:$storyId', body: base64Encode(box)));
        sent++;
      } catch (e) {
        _log.warn('e2ee: story key not sent to $u', e);
      }
    }
    return sent;
  }

  // ---- events ----
  void _onEvent(ApiStreamEvent e) {
    if (_uid == null) return;
    switch (e) {
      case ApiKeysLowEvent():
        unawaited(_serial(() => _upload(full: false)).catchError((Object err) => _log.warn('e2ee: pre-keys not added', err)));
      case ApiKeyChangedEvent():
        unawaited(keysChanged([e.uid]));
      case ApiE2eeInboxEvent():
        unawaited(fetchInbox());
      default:
    }
  }

  void _onSync(OcSyncEvent e) {
    if (_uid == null || e is! OcPulled) return;
    final changed = e.page.keyChanged;
    if (changed != null && changed.isNotEmpty) unawaited(keysChanged(changed));
    if (e.page.inbox == true) unawaited(fetchInbox());
  }

  /// their identity changed (a new device): new session, their sender keys go, mine go to them again
  Future<void> keysChanged(List<String> uids) async {
    for (final u in uids) {
      if (u == _uid) continue;
      await _serial(() async {
        await store.deleteAllSessions(u);
        await store.removeSenderKeysOf(u);
        for (final id in (await _repo.all('sent')).keys) {
          if (id.endsWith('|$u')) await _repo.remove('sent', id);
        }
        _hasKeys.remove(u);
        if (await store.getIdentity(ocAddress(u)) != null) await _markChanged(u);
      });
    }
    _bump();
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
      final mine = (await store.getIdentityKeyPair()).getPublicKey();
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

  Future<void> _ensureLoaded() => _loading ??= () async {
        try {
          for (final r in await _repo.plains()) {
            final env = r.state == 'ok' ? OcEnvelope.fromJson(jsonDecode(r.json) as Map<String, Object?>) : null;
            _plain[r.key] = env;
            if (env != null) _byId[r.id] = env;
          }
          _changedIds.addAll((await _repo.all('changed')).keys);
          (await _repo.all('verified')).forEach((k, v) => _verified[k] = utf8.decode(v));
          _dir = await mediaDir();
        } catch (e) {
          _log.warn('e2ee: kept messages not read', e);
        }
        _loaded = true;
        _bump();
      }();

  static String _keyOf(String id, String b) => '$id:${_digest(b)}';
  final _keys = Expando<String>();
  String _key(ApiMessage m) => _keys[m] ??= _keyOf(m.id, m.cipher!.b);

  Future<void> _keep(String key, String id, OcEnvelope? env) async {
    _plain[key] = env;
    if (env != null) _byId[id] = env;
    await _repo.putPlain(key: key, id: id, ok: env != null, json: env == null ? '{}' : jsonEncode(env.toJson()));
    _bump();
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
    if (!_loaded) {
      unawaited(_ensureLoaded());
      return _line(m, 'e2ee.opening');
    }
    final key = _key(m);
    if (_plain.containsKey(key)) {
      final env = _plain[key];
      return env == null ? _line(m, 'e2ee.cantRead') : _withEnvelope(m, env);
    }
    if (m.id.startsWith('local-')) return m;
    final mine = _mine[_digest(m.cipher!.b)];
    if (mine != null) return _withEnvelope(m, mine);
    if (m.by == _uid || _uid == null) return _line(m, 'e2ee.cantRead');   // (sealed for the others, from another phone)
    if (!_waiting.containsKey(key)) _enqueue(key, m);
    return _line(m, 'e2ee.opening');
  }

  ApiMessage _line(ApiMessage m, String key) => ApiMessage.fromJson({...m.toJson(), 'text': _t(key)});

  ApiMessage _withEnvelope(ApiMessage m, OcEnvelope env) {
    final j = m.toJson();
    // (my edit on its way shows its text at once: the server's sealed copies have no text)
    if (m.text.isEmpty) j['text'] = env.text;
    if (env.sticker != null) j['sticker'] = env.sticker;
    if (env.fwd) j['fwd'] = true;
    final img = env.image, voice = env.voice, video = env.video, doc = env.doc;
    // (a photo is downloaded when the chat shows it, as the data settings say: `sealed:` until it is on the phone)
    if (img != null) j['image'] = {'url': _lazyUrl(img), 'w': img.w ?? 0, 'h': img.h ?? 0, if (img.thumb != null) 'thumb': img.thumb, if (img.size != null) 'size': img.size};
    if (voice != null) j['voice'] = {'url': _fileUrl(voice), 'dur': voice.dur ?? 0, 'peaks': [for (final p in voice.peaks ?? const <double>[]) p.round()]};
    // (a video or a document is big: it is downloaded when it is opened, not when it arrives)
    if (video != null) j['video'] = {'url': _lazyUrl(video), 'dur': video.dur ?? 0, 'w': video.w ?? 0, 'h': video.h ?? 0, if (video.thumb != null) 'thumb': video.thumb, if (video.size != null) 'size': video.size, 'sha256': video.sha};
    if (doc != null) j['doc'] = {'url': _lazyUrl(doc), 'name': doc.name ?? '', 'mime': doc.mime ?? 'application/octet-stream', if (doc.size != null) 'size': doc.size, 'sha256': doc.sha};
    return _withQuote(m, j);
  }

  ApiMessage _withQuote(ApiMessage m, Map<String, Object?> j) {
    final reply = m.reply;
    final env = reply == null || reply.text.isNotEmpty ? null : _byId[reply.id];
    if (env != null) {
      j['reply'] = {
        ...reply!.toJson(),
        'text': env.text.isNotEmpty ? env.text : env.image != null ? _t('chat.photo') : env.voice != null ? _t('chat.voice') : env.video != null ? _t('chat.video') : env.doc != null ? (env.doc!.name ?? _t('chat.document')) : env.sticker != null ? _t('chat.sticker') : '',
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
    unawaited(_serial(() => _openOne(key, m)).whenComplete(() => _pending.remove(key)));
  }

  Future<void> _openOne(String key, ApiMessage m) async {
    if (_plain.containsKey(key)) return;
    final c = m.cipher!, by = m.by;
    try {
      if (by == null) throw const FormatException('no sender');
      final data = base64Decode(c.b);
      final Uint8List plain;
      switch (c.t) {
        case ApiCipherT.pre:
          plain = await _openFrom(by, CiphertextMessage.prekeyType, data);
        case ApiCipherT.msg:
          plain = await _openFrom(by, CiphertextMessage.whisperType, data);
        case ApiCipherT.skm:
          final name = SenderKeyName(m.room, ocAddress(by));
          if (!await store.hasSenderKey(name)) {
            _waiting[key] = m;
            unawaited(fetchInbox());
            return;
          }
          plain = await GroupCipher(store, name).decrypt(data);
        case ApiCipherT.unknown:
          throw const FormatException('unknown kind');
      }
      _waiting.remove(key);
      await _keep(key, m.id, OcEnvelope.decode(plain));
    } on InvalidMessageException catch (e) {
      // a group key I don't have yet (rotated): wait for its box once
      if (c.t == ApiCipherT.skm && !_waiting.containsKey(key)) {
        _waiting[key] = m;
        unawaited(fetchInbox());
        return;
      }
      _log.warn('e2ee: ${m.id} not opened', e);
      _waiting.remove(key);
      await _keep(key, m.id, null);
    } catch (e) {
      _log.warn('e2ee: ${m.id} not opened', e);
      _waiting.remove(key);
      await _keep(key, m.id, null);
    }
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
      final name = SenderKeyName(m.room, ocAddress(m.by ?? ''));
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
  final _fetching = <String>{};

  String _fileUrl(OcSealedFile f) {
    final dir = _dir;
    if (dir == null || f.sha.isEmpty) return '';
    final file = File('${dir.path}/${f.sha}');
    if (file.existsSync()) return file.uri.toString();
    if (_fetching.add(f.sha)) unawaited(_fetch(f));
    return '';
  }

  /// the sealed files that wait to be opened (by their digest)
  final _unopened = <String, OcSealedFile>{};

  /// where a big sealed file is: its path on the phone when it is here, else `sealed:<digest>` (open it to download it)
  String _lazyUrl(OcSealedFile f) {
    final dir = _dir;
    if (dir != null && f.sha.isNotEmpty && File('${dir.path}/${f.sha}').existsSync()) return File('${dir.path}/${f.sha}').uri.toString();
    _unopened[f.sha] = f;
    return 'sealed:${f.sha}';
  }

  /// download, check and decrypt a sealed file that was left for now; the file's address once it is here (null: it
  /// failed)
  Future<String?> openSealed(String sealedUrl) async {
    final sha = sealedUrl.startsWith('sealed:') ? sealedUrl.substring(7) : null;
    final f = sha == null ? null : _unopened[sha];
    if (f == null) return null;
    await _fetch(f);
    final dir = _dir;
    final file = dir == null ? null : File('${dir.path}/${f.sha}');
    return file != null && file.existsSync() ? file.uri.toString() : null;
  }

  Future<void> _keepFile(String sha, List<int> bytes) async {
    final dir = _dir ??= await mediaDir();
    await dir.create(recursive: true);
    await File('${dir.path}/$sha').writeAsBytes(bytes, flush: true);
  }

  Future<void> _fetch(OcSealedFile f) async {
    try {
      final api = locator<ApiService>();
      final data = await api.download(api.fileUrl(f.url));
      if (OcFileCrypto.sha256Hex(data) != f.sha) throw const FormatException('checksum');
      await _keepFile(f.sha, OcFileCrypto.decrypt(data, f.key));
      _bump();
    } catch (e) {
      _log.warn('e2ee: attachment not opened', e);
    } finally {
      _fetching.remove(f.sha);
    }
  }

  /// the bytes of an opened attachment (forwarding it: sealed again for each chat)
  Future<Uint8List?> fileBytes(String url) async {
    if (!url.startsWith('file:')) return null;
    final f = File.fromUri(Uri.parse(url));
    return f.existsSync() ? f.readAsBytes() : null;
  }
}
