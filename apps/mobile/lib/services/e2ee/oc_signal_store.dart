import 'dart:typed_data';

import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';

import '../db/oc_repositories.dart';

/// A member's main phone (docs/CHAT-MOBILE-API.md §8.11): its Signal address is (member id, 1). The devices linked to it
/// have the numbers 2 and up.
const int ocMainDevice = 1;

SignalProtocolAddress ocAddress(String uid, [int n = ocMainDevice]) => SignalProtocolAddress(uid, n);

/// The Signal stores (identity, pre-keys, signed pre-key, sessions, sender keys) on the phone's database
/// (E2eeRepository): the library reads and writes its state here; nothing of it leaves the phone.
///
/// Identities of others' main phones are trusted on first use; a different one later replaces it and is reported by
/// [saveIdentity] (true), so the chat can say "security code changed". A linked device's identity, and those of my own
/// devices ([me]), are only trusted once E2eeService checked them against the main phone's and kept them ([keepIdentity]).
class OcSignalStore extends SignalProtocolStore implements SenderKeyStore {
  OcSignalStore(this._repo);
  final E2eeRepository _repo;

  /// the signed-in member
  String? me;

  // ---- my identity ----
  IdentityKeyPair? _pair;
  int? _registrationId;

  /// made once per sign-in on this phone (E2eeService)
  Future<bool> hasIdentity() async => await _repo.get('identity', 'pair') != null;

  Future<void> setIdentity(IdentityKeyPair pair, int registrationId) async {
    await _repo.put('identity', 'pair', pair.serialize());
    await _repo.put('identity', 'reg', _int(registrationId));
    _pair = pair;
    _registrationId = registrationId;
  }

  @override
  Future<IdentityKeyPair> getIdentityKeyPair() async {
    final p = _pair;
    if (p != null) return p;
    final raw = await _repo.get('identity', 'pair');
    if (raw == null) throw StateError('no identity on this phone');
    return _pair = IdentityKeyPair.fromSerialized(raw);
  }

  @override
  Future<int> getLocalRegistrationId() async {
    final r = _registrationId;
    if (r != null) return r;
    final raw = await _repo.get('identity', 'reg');
    if (raw == null) throw StateError('no identity on this phone');
    return _registrationId = _readInt(raw);
  }

  // ---- others' identities ----
  /// a device's row: the main phone's is the member's id alone (as before there were linked devices)
  static String _of(SignalProtocolAddress a) => a.getDeviceId() == ocMainDevice ? a.getName() : '${a.getName()}.${a.getDeviceId()}';

  Future<void> keepIdentity(SignalProtocolAddress address, IdentityKey identityKey) => _repo.put('remote', _of(address), identityKey.serialize());

  /// the identities of someone's linked devices go (their main phone's stays)
  Future<void> forgetLinked(String uid) => _repo.removeAll('remote', prefix: '$uid.');

  @override
  Future<bool> saveIdentity(SignalProtocolAddress address, IdentityKey? identityKey) async {
    if (identityKey == null) return false;
    final had = await getIdentity(address);
    if (had != null && _same(had.serialize(), identityKey.serialize())) return false;
    await keepIdentity(address, identityKey);
    return had != null;   // replaced: the security code changed
  }

  @override
  Future<bool> isTrustedIdentity(SignalProtocolAddress address, IdentityKey? identityKey, Direction direction) async {
    if (address.getDeviceId() == ocMainDevice && address.getName() != me) return true;
    final known = await getIdentity(address);
    return known != null && identityKey != null && _same(known.serialize(), identityKey.serialize());
  }

  @override
  Future<IdentityKey?> getIdentity(SignalProtocolAddress address) async {
    final raw = await _repo.get('remote', _of(address));
    return raw == null ? null : IdentityKey.fromBytes(raw, 0);
  }

  // ---- one-time pre-keys ----
  @override
  Future<PreKeyRecord> loadPreKey(int preKeyId) async {
    final raw = await _repo.get('prekey', '$preKeyId');
    if (raw == null) throw InvalidKeyIdException('No such prekey record: $preKeyId');
    return PreKeyRecord.fromBuffer(raw);
  }

  @override
  Future<void> storePreKey(int preKeyId, PreKeyRecord record) => _repo.put('prekey', '$preKeyId', record.serialize());

  @override
  Future<bool> containsPreKey(int preKeyId) async => await _repo.get('prekey', '$preKeyId') != null;

  @override
  Future<void> removePreKey(int preKeyId) => _repo.remove('prekey', '$preKeyId');

  // ---- signed pre-key ----
  @override
  Future<SignedPreKeyRecord> loadSignedPreKey(int signedPreKeyId) async {
    final raw = await _repo.get('signed', '$signedPreKeyId');
    if (raw == null) throw InvalidKeyIdException('No such signed prekey record: $signedPreKeyId');
    return SignedPreKeyRecord.fromSerialized(raw);
  }

  @override
  Future<List<SignedPreKeyRecord>> loadSignedPreKeys() async => [for (final v in (await _repo.all('signed')).values) SignedPreKeyRecord.fromSerialized(v)];

  @override
  Future<void> storeSignedPreKey(int signedPreKeyId, SignedPreKeyRecord record) => _repo.put('signed', '$signedPreKeyId', record.serialize());

  @override
  Future<bool> containsSignedPreKey(int signedPreKeyId) async => await _repo.get('signed', '$signedPreKeyId') != null;

  @override
  Future<void> removeSignedPreKey(int signedPreKeyId) => _repo.remove('signed', '$signedPreKeyId');

  // ---- sessions ----
  static String _sessionId(SignalProtocolAddress a) => '${a.getName()}.${a.getDeviceId()}';

  @override
  Future<SessionRecord> loadSession(SignalProtocolAddress address) async {
    final raw = await _repo.get('session', _sessionId(address));
    return raw == null ? SessionRecord() : SessionRecord.fromSerialized(raw);
  }

  @override
  Future<List<int>> getSubDeviceSessions(String name) async {
    final out = <int>[];
    for (final id in (await _repo.all('session', prefix: '$name.')).keys) {
      final d = int.tryParse(id.substring(name.length + 1));
      if (d != null && d != ocMainDevice) out.add(d);
    }
    return out;
  }

  @override
  Future<void> storeSession(SignalProtocolAddress address, SessionRecord record) => _repo.put('session', _sessionId(address), record.serialize());

  @override
  Future<bool> containsSession(SignalProtocolAddress address) async {
    final raw = await _repo.get('session', _sessionId(address));
    return raw != null && SessionRecord.fromSerialized(raw).sessionState.hasSenderChain();
  }

  @override
  Future<void> deleteSession(SignalProtocolAddress address) => _repo.remove('session', _sessionId(address));

  @override
  Future<void> deleteAllSessions(String name) => _repo.removeAll('session', prefix: '$name.');

  // ---- sender keys (groups) ----
  static String _senderId(SenderKeyName n) => '${n.groupId}|${_of(n.sender)}';

  @override
  Future<void> storeSenderKey(SenderKeyName senderKeyName, SenderKeyRecord record) => _repo.put('sender', _senderId(senderKeyName), record.serialize());

  @override
  Future<SenderKeyRecord> loadSenderKey(SenderKeyName senderKeyName) async {
    final raw = await _repo.get('sender', _senderId(senderKeyName));
    return raw == null ? SenderKeyRecord() : SenderKeyRecord.fromSerialized(raw);
  }

  Future<bool> hasSenderKey(SenderKeyName n) async => await _repo.get('sender', _senderId(n)) != null;

  Future<void> removeSenderKey(SenderKeyName n) => _repo.remove('sender', _senderId(n));

  /// someone's sender keys in every group (their identity changed: they make new ones); [n]: of that device alone
  Future<void> removeSenderKeysOf(String uid, {int? n}) async {
    for (final id in (await _repo.all('sender')).keys) {
      final who = id.substring(id.lastIndexOf('|') + 1);
      if (n != null ? who == _of(ocAddress(uid, n)) : who == uid || who.startsWith('$uid.')) await _repo.remove('sender', id);
    }
  }

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static Uint8List _int(int v) => Uint8List(4)..buffer.asByteData().setUint32(0, v);
  static int _readInt(Uint8List b) => b.buffer.asByteData(b.offsetInBytes, 4).getUint32(0);
}
