import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/oc_error.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'backup_service.dart';
import 'chat_service.dart';
import 'db/oc_repositories.dart';
import 'e2ee/oc_sealed.dart';
import 'e2ee_service.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'security_service.dart';
import 'story_service.dart';
import 'sync_service.dart';

/// Where a device that is being linked stands.
enum OcLinking { no, waiting, bringing }

/// TalkBie on more than one device (docs/CHAT-MOBILE-API.md §8.11, docs/ENCRYPTION.md "Linked devices"): one main phone and
/// the devices it approved. Sealing for each of them is E2eeService's work; here is the rest:
/// - **linking**: the new device waits ([linking]) until the main phone compared the code and approved it ([approve]);
/// - **its chats**: the main phone sends what only phones have (what sealed messages say, deleted and saved messages, what
///   I read: the content of a backup), sealed with a key only that device gets;
/// - **the same everywhere**: what I read, delete for me, clear, save or mark as unread here goes to my others ([note]).
class DevicesService with ListenableServiceMixin {
  DevicesService() {
    listenToReactiveValues([_version]);
  }

  final _version = ReactiveValue<int>(0);
  final _log = locator<LoggerService>();
  E2eeRepository get _repo => E2eeRepository();
  OcApi get _api => locator<ApiService>().api;
  E2eeService get _e2ee => locator<E2eeService>();
  SecurityService get _security => locator<SecurityService>();

  /// how long a new device waits for its chats before it opens without them (they still come later)
  static Duration bringFor = const Duration(seconds: 40);

  /// what I do here goes to my other devices this long after (several at once)
  static Duration tellAfter = const Duration(seconds: 2);

  final _subs = <StreamSubscription<Object?>>[];
  Timer? _bringTimer, _tellTimer;
  final _offered = <String>{};

  OcLinking _linking = OcLinking.no;
  OcLinking get linking => _linking;

  /// this is a device linked to the main phone
  bool get linked => _e2ee.linked;

  /// I have other devices (approved)
  bool get several => _e2ee.others.isNotEmpty;

  /// my devices beside this one (after [load])
  List<ApiOtherDevice> get others => _security.devices?.others ?? const [];

  /// how many can be linked to the main phone (after [load])
  int get max => _security.devices?.max ?? 0;

  Future<void> load() => _security.load();

  void _changed() => _version.value++;

  // ---- start / stop ----
  void attach() {
    if (_subs.isNotEmpty) return;
    _e2ee.onOwn = _own;
    _subs
      ..add(_e2ee.mineChanged.listen((_) => _mine()))
      ..add(locator<LiveService>().events.listen((e) {
        if (e is ApiDeviceLinkEvent) unawaited(_offer(e.id));
      }))
      // (online and up to date: what is still owed goes)
      ..add(locator<SyncService>().events.listen((e) {
        if (e is OcPulled) unawaited(_owed());
      }));
  }

  /// signed out (what was kept goes with the phone's database)
  void reset() {
    _bringTimer?.cancel();
    _tellTimer?.cancel();
    _tellTimer = null;
    _state = {};
    _stateRead = false;
    _offered.clear();
    _linking = OcLinking.no;
    _changed();
  }

  /// At start: is this device still waiting for the main phone?
  Future<bool> waitsHere() async {
    try {
      if (await _repo.text('unapproved') != '1') return false;
    } catch (e) {
      _log.warn('devices: not read', e);
      return false;
    }
    wait();
    return true;
  }

  /// signed in as a linked device: nothing opens until the main phone approved it
  void wait() {
    _linking = OcLinking.waiting;
    _changed();
  }

  void _mine() {
    if (_e2ee.unapproved) {
      if (_linking != OcLinking.waiting) wait();
      final nav = locator<NavigationService>();
      if (nav.currentRoute != Routes.linkWaitingView) unawaited(nav.clearStackAndShow(Routes.linkWaitingView));
    } else if (_linking == OcLinking.waiting && linked) {
      _linking = OcLinking.bringing;
      _bringTimer?.cancel();
      _bringTimer = Timer(bringFor, brought);
    }
    if (_e2ee.toApprove case final id?) unawaited(_offer(id));
    _changed();
  }

  /// the chats are here (or no longer waited for)
  void brought() {
    _bringTimer?.cancel();
    if (_linking != OcLinking.bringing) return;
    _linking = OcLinking.no;
    _changed();
  }

  // ---- on the main phone ----
  /// Someone signed in on [id] and wants to use both: the page to compare the codes (once each time the app runs).
  Future<void> _offer(String id) async {
    if (linked) return;
    final nav = locator<NavigationService>();
    if (nav.currentRoute == Routes.linkApproveView) return _changed();   // (the page asks again)
    if (_offered.add(id)) unawaited(nav.navigateToLinkApproveView(id: id));
  }

  /// The codes are the same: [d] is one of my devices from now on, and gets my chats.
  Future<void> approve(ApiOtherDevice d) async {
    await _e2ee.approve(id: d.id, n: d.n, identityKey: d.identityKey!);
    await _owe(d.n);
    unawaited(_owed());
    unawaited(load().catchError((Object _) {}));
  }

  /// sign a device out (from the main phone)
  Future<void> remove(String id) async {
    await _api.deviceRemove(ApiDeviceRemoveInput(id: id));
    _offered.remove(id);   // (signed in again there: asked again)
    unawaited(load().catchError((Object _) {}));
  }

  // ---- its chats ----
  static const _owes = 'owesHistory', _gift = 'history';

  Future<Set<int>> _owing() async => {for (final x in (await _repo.text(_owes) ?? '').split(',')) ?int.tryParse(x)};
  Future<void> _owe(int n, {bool on = true}) async {
    final all = await _owing();
    on ? all.add(n) : all.remove(n);
    await _repo.setText(_owes, all.join(','));
  }

  Future<void>? _busy;

  /// what is still to do between my devices: chats to send, chats to take, changes to tell
  Future<void> _owed() => _busy ??= () async {
        try {
          for (final n in await _owing()) {
            if (_e2ee.others.contains(n)) await _give(n);
            await _owe(n, on: false);
          }
          await _take();
          await _tell();
        } on OcError catch (e) {
          _log.warn('devices: not done yet', e);   // (after the next sync)
        } catch (e, s) {
          _log.error('devices: chats not passed on', e, s);
        }
      }()
          .whenComplete(() => _busy = null);

  Future<void> _give(int n) async {
    final key = OcFileCrypto.randomBytes(32);
    final file = await BackupService.seal({...await locator<BackupService>().content(), 'stories': await locator<StoryService>().keysHere()}, key);
    final up = await _api.file(
      file: OcUpload(bytes: file.data, filename: 'f.bin', contentType: 'application/octet-stream'),
      kind: 'doc',
      sha256: file.sha,
      own: 'true',
    );
    await _e2ee.tellMine({'k': 'history', 'url': up.url, 'key': base64Encode(key), 'sha': file.sha, 'size': file.data.length}, to: n);
  }

  /// the chats the main phone sent: its note is kept until they are in, so a lost connection only delays them
  Future<void> _take() async {
    final raw = await _repo.text(_gift);
    if (raw == null || raw.isEmpty) return;
    final j = jsonDecode(raw) as Map<String, Object?>;
    final Uint8List data;
    try {
      data = await locator<ApiService>().downloadMine(j['url'] as String, size: (j['size'] as num?)?.toInt() ?? 0);
    } on OcError catch (e) {
      if (!e.gone && !e.notAllowed) rethrow;
      // (kept a day on the server: ask the main phone for them again)
      await _repo.setText(_gift, '');
      return _e2ee.tellMine({'k': 'history?'}, to: 1);
    }
    try {
      final content = await BackupService.open(data, base64Decode(j['key'] as String), j['sha'] as String?);
      await locator<BackupService>().takeIn(content);
      for (final e in (content['stories'] as Map? ?? const {}).entries) {
        await locator<StoryService>().keepKeys('${e.key}', '${e.value}');
      }
    } finally {
      await _repo.setText(_gift, '');
    }
    brought();
  }

  Future<void> _own(int from, Map<String, Object?> what) async {
    switch (what['k']) {
      case 'history' when linked && from == 1:
        await _repo.setText(_gift, jsonEncode(what));
        unawaited(_owed());
      case 'history?' when !linked:
        await _owe(from);
        unawaited(_owed());
      case 'state':
        for (final kind in (what['s'] as Map).entries) {
          for (final e in (kind.value as Map).entries) {
            try {
              await locator<ChatService>().applyMine('${kind.key}', '${e.key}', e.value);
            } catch (err) {
              _log.warn('devices: ${kind.key} not taken over', err);
            }
          }
        }
    }
  }

  // ---- the same on all my devices ----
  /// told to the others soon: kind (seen, unread, clear, del, saved, by, shield) → id → value (the last one wins)
  Map<String, Map<String, Object?>> _state = {};
  bool _stateRead = false;
  static const _pending = 'tellMine';

  /// I did this here ([ChatService]): my other devices follow. Kept on the phone until told.
  void note(String kind, String id, Object? value) {
    if (!several) return;
    (_state[kind] ??= {})[id] = value;
    _tellTimer ??= Timer(tellAfter, () {
      _tellTimer = null;
      unawaited(_owed());
    });
    unawaited(_keepState());
  }

  Future<void> _readState() async {
    if (_stateRead) return;
    _stateRead = true;
    final raw = await _repo.text(_pending);
    if (raw == null || raw.isEmpty) return;
    final older = (jsonDecode(raw) as Map).cast<String, Object?>();
    for (final k in older.entries) {
      _state[k.key] = {...(k.value as Map).cast<String, Object?>(), ...?_state[k.key]};
    }
  }

  Future<void> _keepState() async {
    try {
      await _readState();
      await _repo.setText(_pending, _state.isEmpty ? '' : jsonEncode(_state));
    } catch (e) {
      _log.warn('devices: changes not kept', e);
    }
  }

  /// a box holds 64 KB
  static const _boxful = 30 * 1024;

  Future<void> _tell() async {
    await _readState();
    if (_state.isEmpty) return;
    final now = _state;
    _state = {};
    if (several) {
      try {
        var part = <String, Map<String, Object?>>{}, size = 0;
        for (final k in now.entries) {
          for (final e in k.value.entries) {
            var v = e.value;
            if (utf8.encode(jsonEncode(v)).length > _boxful) v = ocWithoutThumbs(v);
            final n = utf8.encode(jsonEncode([e.key, v])).length;
            if (size > 0 && size + n > _boxful) {
              await _e2ee.tellMine({'k': 'state', 's': part});
              part = {};
              size = 0;
            }
            (part[k.key] ??= {})[e.key] = v;
            size += n;
          }
        }
        if (part.isNotEmpty) await _e2ee.tellMine({'k': 'state', 's': part});
      } catch (_) {
        // (what was done meanwhile is newer)
        for (final k in now.entries) {
          _state[k.key] = {...k.value, ...?_state[k.key]};
        }
        await _keepState();
        rethrow;
      }
    }
    await _keepState();
  }
}
