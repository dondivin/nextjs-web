import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_features.dart';
import '../constants/oc_limits.dart';
import '../constants/oc_storage_keys.dart';
import '../models/gif.dart';
import '../models/chat_room.dart';
import '../utils/chat_lines.dart';
import '../utils/links.dart';
import '../utils/message_rules.dart';
import '../utils/format.dart';
import 'api/generated/api_models.g.dart';
import 'api/oc_watch.dart';
import 'api_service.dart';
import 'transfer_service.dart';
import 'config_service.dart';
import 'data_service.dart';
import 'devices_service.dart';
import 'e2ee_service.dart';
import 'expiry_service.dart';
import 'db/oc_database.dart' show OcErased;
import 'db/oc_repositories.dart';
import 'media_service.dart';
import 'message_files_service.dart';
import 'live_service.dart';
import 'notice_service.dart';
import 'logger_service.dart';
import 'room_marks_service.dart';
import 'saved_service.dart';
import 'session_service.dart';
import 'storage_service.dart';
import 'sync_service.dart';
import 'wallpaper_service.dart';
import 'api/generated/api_client.g.dart' show OcUpload;
import '../models/oc_error.dart';
import '../models/place.dart';
import '../models/poll.dart';
import '../models/space.dart';
import '../models/video_cut.dart';

/// A view-once photo, for me: I can open it · I sent it · I opened it (or this phone can't) · nobody opened it in time.
enum OcOnceState { ready, sent, opened, expired }

/// Everything the chat knows, built from the stream (docs/CHAT-MOBILE-API.md §7): `hello` replaces it all, then every
/// event updates it. Conversations, messages, people, who is online and typing, requests, receipts, matches.
/// Unread counts come from the last message seen per room, kept on the phone (API §12). The last `hello` is kept too,
/// so the list shows offline. Screens read it; nothing else keeps chat data. Messages and my messages on their way
/// are also kept in the phone's database (SyncService and lib/services/db/): they show after a restart and offline,
/// and what I send waits in the send queue until it reaches the server.
class ChatService with ListenableServiceMixin, WidgetsBindingObserver {
  ChatService() {
    listenToReactiveValues([_version]);
    WidgetsBinding.instance.addObserver(this);
    awayAt = DateTime.tryParse(_storage.read(OcStorageKeys.awayAt) ?? '');
    _sync.canRun = () => uid != null && locator<SessionService>().signedIn;
    _sync.events.listen(_onSync);
  }

  // ---- J2 while you were away: when the app last went to the background ----
  DateTime? awayAt;

  /// away this long before the catch-up shows
  static const awayEnough = Duration(minutes: 20);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_rememberTimer?.isActive ?? false) unawaited(rememberNow());   // (a change still waiting to be saved goes now)
      final now = DateTime.now();
      if (awayAt == null || awayAt!.isBefore(now.subtract(const Duration(seconds: 5)))) {
        unawaited(_storage.write(OcStorageKeys.awayAt, now.toIso8601String()));
      }
    } else if (state == AppLifecycleState.resumed) {
      awayAt = DateTime.tryParse(_storage.read(OcStorageKeys.awayAt) ?? '');
      unawaited(_sync.run());   // what waits goes, what changed comes
      unawaited(_config.refresh());
      _changed();
    }
  }

  /// the catch-up is there: away long enough, and something new since
  bool get catchUpReady {
    final a = awayAt;
    if (a == null || DateTime.now().difference(a) < awayEnough || !ready) return false;
    return catchUpMatches().isNotEmpty || catchUpChats().isNotEmpty;
  }

  /// match rooms with goals since I left: (room, the goal rows since)
  List<({OcRoom room, List<ApiMessage> goals, int count})> catchUpMatches() {
    final since = awayAt?.millisecondsSinceEpoch ?? 0;
    return [
      for (final r in rooms)
        if (r.isMatch)
          if (messages(r.id).where((m) => m.ts > since && m.ev != null && const {ApiMatchEventK.goal, ApiMatchEventK.own, ApiMatchEventK.pen}.contains(m.ev!.k)).toList() case final g when g.isNotEmpty)
            (room: r, goals: g, count: messages(r.id).where((m) => m.ts > since && m.ev == null).length),
    ];
  }

  /// other chats with unread messages, the most first
  List<OcRoomRow> catchUpChats() {
    final out = [for (final r in rows(OcRoomFilter.all)) if (r.unread > 0) r];
    out.sort((a, b) => b.unread.compareTo(a.unread));
    return out;
  }

  /// seen: no catch-up until I leave again
  Future<void> doneCatchUp() async {
    awayAt = null;
    await _storage.write(OcStorageKeys.awayAt, null);
    _changed();
  }

  final _live = locator<LiveService>();
  final _config = locator<ConfigService>();
  final _storage = locator<StorageService>();
  final _log = locator<LoggerService>();
  final _sync = locator<SyncService>();
  final _marks = locator<RoomMarksService>();
  final _saved = locator<SavedService>();

  final _version = ReactiveValue<int>(0);
  StreamSubscription<ApiStreamEvent>? _sub;

  // ---- state (replaced by each hello) ----
  ApiHelloEvent? _hello;
  final profiles = <String, ApiProfile>{};
  final _msgs = <String, List<ApiMessage>>{};
  final rels = <String, ApiPmRel>{};

  /// My contacts (accepted private chats), by name: New chat and New call list them.
  List<String> get contacts => [for (final r in rels.values) if (r.status == ApiPmRelStatus.accepted) r.uid]
    ..sort((a, b) => nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase()));

  /// my contacts whose name or @username has every typed word ("@ana" looks at the username)
  List<String> contactsMatching(String q) {
    final words = q.trim().toLowerCase().replaceAll('@', ' ').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return [
      for (final id in contacts)
        if (words.every('${nameOf(id)} ${profiles[id]?.username ?? ''}'.toLowerCase().contains)) id,
    ];
  }
  List<ApiGroup> groups = const [];
  List<ApiMatch>? _matches;
  final _peers = <String, ApiPeer>{};
  final _receipts = <String, Map<String, ApiReceipt>>{};
  final threads = <String, ApiThreadInfo>{};
  ApiAgent? agent;
  bool _canPost = false;
  Set<String> mutedRooms = {};

  /// notifications show the message text on the lock screen (F4)
  bool lockText = true;
  Map<String, int> _seen = {};

  /// members who can't post right now (moderation)
  Map<String, bool> _modMuted = {};

  /// the team: open reports per message id
  Map<String, int> reports = {};

  /// messages I reported
  Set<String> myReports = {};

  /// rooms whose older messages are all loaded
  final _complete = <String>{};

  /// when the data shown was received (null: nothing yet)
  DateTime? dataAt;

  /// the data comes from the copy kept on the phone, not from the stream (offline)
  bool fromKept = false;

  // ---- reading ----
  bool get ready => _hello != null;

  /// The list can show: the first `hello` (kept on the phone or from the server) is applied AND its messages are read
  /// back from the phone, so the chats appear once, complete (never names first and their last messages later).
  /// Stays true while signed in (later hellos update the list in place).
  bool get listReady => ready && _listReady;
  bool _listReady = false;

  /// Done when the copy kept on the phone is on screen (or there is none): the start waits for it, like WhatsApp,
  /// so the chat list is complete in its first frame.
  Future<void> get keptLoaded => _keptRun;
  Future<void> _keptRun = Future.value();
  String? get uid => _hello?.uid;
  bool get staff => _hello?.staff ?? false;
  bool get canEdit => _hello?.canEdit ?? false;
  bool get canPost => _canPost;
  bool get guest => uid == null;
  ApiPerms? get perms => _hello?.perms;

  /// my role may create groups, or channels (the team: both)
  bool canCreate(ApiGroupKind kind) => canEdit || (kind == ApiGroupKind.channel ? perms?.createChannels : perms?.createGroups) == true;
  ApiMe? get me => _hello?.me;
  List<ApiMatch> get matches => _matches ?? _config.config?.matches ?? const [];

  /// the messages of a conversation (app id), oldest first
  List<ApiMessage> messages(String room) {
    final since = _since(room);
    // (sealed messages as they read once opened on this phone: E2eeService)
    return [for (final m in _held(room)) if (since == 0 || !_beforeMe(m, since)) _e2ee.show(m)];
  }

  /// the messages of a conversation as the server gave them (still sealed): what the lists here are made of. Never keep
  /// what [messages] gives: a message still waiting would keep the words of that line for good.
  List<ApiMessage> _held(String room) {
    final to = _clearedTo(room);
    return [for (final m in _msgs[room] ?? const <ApiMessage>[]) if ((to == 0 || !ocCleared(m, to)) && !ocExpired(m)) m];
  }

  /// an encrypted group: when I joined it (0: another chat)
  int _since(String room) {
    final g = groupOf(room);
    return g?.e2ee == true ? g!.since ?? 0 : 0;
  }

  /// From before I joined an encrypted group: nobody sealed it for me, so it isn't shown at all (one I did open, before I
  /// left and came back, is). That the group was made stays: the chat begins there.
  bool _beforeMe(ApiMessage m, int since) => m.ts < since && m.sys?.k != ApiMessageSysK.created && (m.cipher == null || _e2ee.isOpen(m) != true);

  /// why [m] has nothing to show on this phone (null: it has)
  OcUnopened? unopened(ApiMessage m) => _e2ee.unopened(m);

  /// I cleared this chat up to then (ms; 0: never)
  int _clearedTo(String room) => _marks.clearedTo(OcRoomIds.stored(room, uid: uid));

  E2eeService get _e2ee => locator<E2eeService>();

  /// bumped on every change: views rebuild on it
  int get version => _version.value;

  /// Start following the stream (once, at start-up), with the copy kept on the phone until `hello` arrives.
  void attach() {
    if (_sub == null) {
      _sub = _live.events.listen(_onEvent);
      // the network is back: send what waits, take what changed
      final data = locator<DataService>();
      data.backOnline.listen((_) => unawaited(_sync.run()));
      data.watch();
      _e2ee.opened.listen((_) {
        _changed();
        _wantArrived();
      });
      _marks.addListener(_changed);
      _saved.addListener(_changed);
      // what the phone keeps is what shows: a stored change reads those rooms again (database first, then screen)
      _sync.messages.changes.listen(_storedChanged);
      _sync.messages.erased.listen(_erased);
      locator<ExpiryService>().start();
    }
    if (!ready) _useKept();
  }

  void _changed() => _version.value++;

  // ---- events ----
  void _onEvent(ApiStreamEvent e) {
    try {
      switch (e) {
        case ApiHelloEvent():
          _applyHello(e, kept: false);
        case ApiMsgEvent():
          _mergeProfiles(e.profiles);
          final room = OcRoomIds.app(e.m.room, uid: uid, staff: staff);
          final fresh = room != null && !messages(room).any((x) => x.id == e.m.id);
          // kept on the phone first; the screen shows it once the database has it (_storedChanged)
          if (fresh && e.m.by != uid && e.m.deleted != true && _arrived.length < 200) _arrived.add(e.m.id);
          _keeps ? _store([e.m], changes: true) : _putMessage(e.m);
          _notePinned(e.m);
          _delivered(e.m);
          // a goal just now (not one sent again): the open match room shows the goal moment
          if (fresh && e.m.ev != null && const {ApiMatchEventK.goal, ApiMatchEventK.own, ApiMatchEventK.pen}.contains(e.m.ev!.k) && e.m.ev!.off != true) {
            _goals.add((room: room, message: e.m));
          }
        case ApiPeersDeltaEvent():
          final gone = [for (final c in e.del) ?_peers.remove(c)];
          for (final p in e.set) {
            _peers[p.c] = p;
          }
          gone.forEach(_left);
        case ApiReceiptEvent():
          _putReceipt(e.receipt);
        case ApiPmEvent():
          _mergeProfiles(e.profiles);
          if (e.rel.status == ApiPmRelStatus.none) {
            rels.remove(e.uid);
          } else {
            rels[e.uid] = e.rel;
          }
        case ApiGroupsEvent():
          unawaited(refreshGroups());
        case ApiMatchesEvent():
          _matches = e.matches;
        case ApiProfilesEvent():
          _mergeProfiles(e.profiles);
        case ApiThreadEvent():
          _mergeProfiles(e.profiles);
          threads[e.uid] = e.info;
        case ApiAgentEvent():
          agent = e.agent;
        case ApiAccessEvent():
          _canPost = e.canPost;
        case ApiModEvent():
          _modMuted = Map.of(e.muted);
        case ApiReportsEvent():
          reports = Map.of(e.counts);
        case ApiMyReportsEvent():
          myReports = e.ids.toSet();
        default:
          return;   // rolesChanged (LiveService), error, unknown
      }
    } catch (err, s) {
      _log.error('chat: event ${e.runtimeType} not applied', err, s);
      return;
    }
    // (who is online, the board and plain messages change all the time; the rest is saved to the phone at once)
    final lists = e is! ApiPeersDeltaEvent && e is! ApiMatchesEvent && e is! ApiHelloEvent && e is! ApiGroupsEvent && (e is! ApiMsgEvent || e.profiles != null);
    if (lists && _keeps && ready && !fromKept) {
      // my lists (chats, groups, receipts, people): saved to the phone first, then shown
      unawaited(_rememberBatched().whenComplete(_changed));
      return;
    }
    if (e is ApiMsgEvent && _keeps) return;   // (shown once stored)
    _changed();
    _wantArrived();
  }

  /// messages that came while the app is open: their files are downloaded then, before the chat is opened (those whose kind
  /// comes by itself)
  final _arrived = <String>{};

  void _wantArrived() {
    if (_arrived.isEmpty) return;
    for (final e in _msgs.entries) {
      for (final raw in e.value.reversed.take(30)) {
        if (!_arrived.contains(raw.id) || unopened(raw) != null) continue;   // (an encrypted one: once it is opened)
        _arrived.remove(raw.id);
        final m = _e2ee.show(raw);
        if (!hidden(e.key, m) && !hidesAuthor(e.key, m.by)) locator<MessageFilesService>().want(m);
      }
    }
  }

  Timer? _rememberTimer;

  /// Save the lists the stream changed (my chats, groups, receipts, threads, people) to the phone's database: a short
  /// wait first, so a burst of events is one write.
  void _rememberSoon() {
    if (!_keeps || fromKept || !ready) return;
    _rememberTimer?.cancel();
    _rememberTimer = Timer(const Duration(milliseconds: 500), () => unawaited(rememberNow()));
  }

  Future<void>? _batched;

  /// one write for a burst of events in the same moment (receipts arrive many at once)
  Future<void> _rememberBatched() => _batched ??= Future(() async {
        _batched = null;
        await rememberNow();
      });

  Future<void> rememberNow() async {
    _rememberTimer?.cancel();
    if (!_keeps || fromKept || !ready) return;
    try {
      await _sync.remember({
        'pms': [for (final r in rels.values) r.toJson()],
        'groups': [for (final g in groups) g.toJson()],
        'threads': {for (final t in threads.entries) t.key: t.value.toJson()},
        'agent': agent?.toJson(),
        'muted': _modMuted,
        'reports': reports,
        'myReports': myReports.toList(),
        'canPost': _canPost,
        'receipts': [for (final m in _receipts.values) for (final r in m.values) r.toJson()],
      }, Map.of(profiles));
    } catch (e) {
      _log.warn('chat: lists not kept', e);
    }
  }

  void _applyHello(ApiHelloEvent h, {required bool kept, DateTime? at}) {
    // signed in here, but the server sees a guest: the sign-in ended on the server (expired, revoked)
    if (!kept && h.uid == null && locator<SessionService>().signedIn) {
      unawaited(locator<SessionService>().ended(byServer: true));
      return;
    }
    final before = _hello?.uid;
    _hello = h;
    _pinned = null;   // (the account's lists come with every hello)
    _folders = null;
    _teams = null;
    _archived = null;
    fromKept = kept;
    dataAt = at ?? DateTime.now();
    profiles
      ..clear()
      ..addAll(h.profiles);
    // a fresh hello for this account: its messages go to the phone first and show from there (_afterHello stores
    // them, _storedChanged reads them back); the messages on screen stay meanwhile. Another account: start clean.
    final viaPhone = !kept && _keeps && (before == null || before == h.uid);
    if (!viaPhone || (before != null && before != h.uid)) _msgs.clear();
    rels
      ..clear()
      ..addEntries(h.pms.map((r) => MapEntry(r.uid, r)));
    groups = h.groups;
    _noneLeaving();
    _peers
      ..clear()
      ..addEntries(h.peers.map((p) => MapEntry(p.c, p)));
    _receipts.clear();
    threads
      ..clear()
      ..addAll(h.threads ?? const {});
    agent = h.agent;
    _canPost = h.canPost;
    _modMuted = Map.of(h.muted);
    reports = Map.of(h.reports ?? const {});
    myReports = h.myReports.toSet();
    _complete.clear();
    if (!kept) _matches = null;   // the board from the configuration until a `matches` event
    if (!viaPhone) {
      for (final m in h.messages) {
        _append(m.room, m);
      }
      for (final m in h.myDm) {
        final room = OcRoomIds.app(m.room, uid: h.uid, staff: h.staff);
        if (room != null) _append(room, m);
      }
      h.pmMsgs.forEach((other, list) => _msgs[OcRoomIds.pm(other)] = List.of(list));
      h.gMsgs.forEach((id, list) => _msgs[OcRoomIds.group(id)] = List.of(list));
      _msgs.updateAll((_, list) => _inOrder(list));
    }
    for (final r in h.receipts) {
      _putReceipt(r);
    }
    if (_deletedForMe.isNotEmpty) {
      for (final list in _msgs.values) {
        list.removeWhere((m) => _deletedForMe.contains(m.id));
      }
    }
    _seen = _readSeen();
    if (!kept) {
      unawaited(_keep(h));
      if (!guest && !staff) unawaited(_loadMuted());
    }
    _changed();
    _helloRun = _afterHello(h, kept: kept);
  }

  Future<void> _helloRun = Future.value();

  /// Done once what came is kept and read back: the hello's storing, the writes waiting, the rooms being read again
  /// (tests wait on it; the screen needs nothing, it is told when the data is there).
  Future<void> idle() async {
    for (var i = 0; i < 50; i++) {
      await _helloRun;
      await _writes;
      await _batched;
      await _reloadRun;
      await Future<void>.delayed(Duration.zero);
      if (!_reloading && _dirty.isEmpty && _batched == null) return;
    }
  }

  // ---- the chat kept in the phone's database ----
  bool get _keeps => uid != null && locator<SessionService>().signedIn;

  /// After a `hello`: keep its messages (a fresh one), add what the database has beyond it (older messages, mine
  /// still on their way), then sync. A kept `hello` uses the database only when it holds this account's data.
  Future<void> _afterHello(ApiHelloEvent h, {required bool kept}) async {
    await _afterHelloWork(h, kept: kept);
    // the messages read back too: the list shows now, complete
    await _reloadRun;
    if (identical(_hello, h) && !_listReady) {
      _listReady = true;
      _changed();
    }
  }

  Future<void> _afterHelloWork(ApiHelloEvent h, {required bool kept}) async {
    final me = h.uid;
    if (me == null || !locator<SessionService>().signedIn) return;
    try {
      if (kept) {
        if (await _sync.state.owner() != me) return;
      } else {
        _sync.resume();
        await _sync.adoptHello(h);
      }
      // (from the kept list too: what waits in the queue is sent below, before the stream answers, and must be sealed)
      unawaited(_e2ee.start(uid: me, staff: h.staff));
      if (!identical(_hello, h)) return;   // (a newer hello came meanwhile: it does this)
      await _marks.load();
      await _saved.open(me).onError((Object e, _) => _log.warn('chat: saved messages not read', e));
      await locator<WallpaperService>().load();
      await _mergeLocal();
    } catch (e, s) {
      _log.error('chat: phone database not used', e, s);
    }
    if (identical(_hello, h)) unawaited(_sync.run());
  }

  Future<void> _mergeLocal() async {
    _deletedForMe = await _sync.hidden.ids();
    for (final list in _msgs.values) {
      list.removeWhere((m) => _deletedForMe.contains(m.id));
    }
    final stored = await _sync.messages.recent();
    final queued = await _sync.outbox.all();
    final known = {for (final r in rooms) r.id};
    for (final list in stored.values) {
      for (final m in list) {
        final room = OcRoomIds.app(m.room, uid: uid, staff: staff);
        if (room != null && (known.contains(room) || _msgs.containsKey(room))) _putMessage(m, store: false, onlyNew: true);
      }
    }
    for (final q in queued) {
      if (!q.kind.isMessage) {
        _pendingChanges[q.clientId] = q;
        q.kind == OcOutboxKind.setting ? _applySetting(q) : _applyChange(q);
        continue;
      }
      final list = _msgs[q.room] ??= [];
      if (!list.any((x) => x.clientId == q.clientId)) _insertByTime(list, q.local);
      _states[q.clientId] = q.failed ? OcSendState.failed : OcSendState.pending;
      if (q.payload['place'] case [final int at, final int of]) _places[q.clientId] = (at, of);
      if (q.failed) _say(q.clientId, int.tryParse(q.lastError ?? '0') == null ? q.lastError : null);
    }
    _changed();
  }

  /// The time shown on a message, and its place in the chat: it never changes. Mine: when I wrote it (it may have
  /// waited for the network); others': when it reached the server. What compares with the server (unread, ticks,
  /// pages of history, the edit limit) uses `ts`.
  int timeOf(ApiMessage m) => m.by != null && m.by == uid ? m.sentAt ?? m.ts : m.ts;

  /// [list] in the order it shows (same times: as they come)
  List<ApiMessage> _inOrder(Iterable<ApiMessage> list) {
    final out = <ApiMessage>[];
    for (final m in list) {
      _insertByTime(out, m);
    }
    return out;
  }

  /// the oldest and the newest server time in [list] (one that waited shows higher up than its `ts`)
  static int _oldest(Iterable<ApiMessage> list) => list.fold(list.first.ts, (a, m) => m.ts < a ? m.ts : a);
  static int _newest(Iterable<ApiMessage> list) => list.fold(list.first.ts, (a, m) => m.ts > a ? m.ts : a);

  void _insertByTime(List<ApiMessage> list, ApiMessage m) {
    var at = list.length;
    while (at > 0 && timeOf(list[at - 1]) > timeOf(m)) {
      at--;
    }
    list.insert(at, m);
  }

  /// what the sync engine did: a queued message sent, waiting or refused; a page of changes
  void _onSync(OcSyncEvent e) {
    try {
      switch (e) {
        case OcSent():
          _pendingChanges.remove(e.clientId);
          if (e.item case final q? when q.kind == OcOutboxKind.setting) {
            _settingSaved(q, e.result);
          } else if (e.item?.kind.isMessage ?? true) {
            _keepMine(e);
            _sent(e.clientId, e.room, e.id, preview: e.item?.payload['preview']);
          }
        case OcWaiting():
          if (_states.containsKey(e.clientId)) _states[e.clientId] = OcSendState.pending;
        case OcRefused():
          if (e.item case final q? when q.kind == OcOutboxKind.setting) {
            _pendingChanges.remove(e.clientId);
            _undoSetting(q);
          } else if (e.item case final q? when !q.kind.isMessage) {
            _pendingChanges.remove(e.clientId);
            _undo(q);
          } else if (_states.containsKey(e.clientId)) {
            _states[e.clientId] = OcSendState.failed;
            _say(e.clientId, e.error.status > 0 ? e.error.message : null);
          }
        case OcDropped():
          _states.remove(e.clientId);
          _places.remove(e.clientId);
        case OcPulled():
          _applyPulled(e.page);
      }
    } catch (err, s) {
      _log.error('chat: sync result not applied', err, s);
      return;
    }
    _changed();
  }

  /// a page of `sync` (already in the database): messages, deletions, people; my lists come whole
  void _applyPulled(ApiSyncResult r) {
    if (r.reset == true) {
      _live.restart();   // too far behind: a new hello replaces it all
      return;
    }
    _mergeProfiles(r.profiles);
    (r.messages ?? const <ApiMessage>[]).forEach(_notePinned);
    // (with the phone's database the messages come back through it: _storedChanged)
    for (final m in _keeps ? const <ApiMessage>[] : r.messages ?? const <ApiMessage>[]) {
      _putMessage(m, store: false);
    }
    final gone = {for (final d in r.deleted ?? const <ApiSyncResultDeletedItem>[]) d.id};
    if (gone.isNotEmpty && !_keeps) {
      for (final list in _msgs.values) {
        list.removeWhere((m) => gone.contains(m.id));
      }
    }
    if (r.pms case final pms?) {
      rels
        ..clear()
        ..addEntries(pms.map((x) => MapEntry(x.uid, x)));
    }
    if (r.groups case final g?) groups = g;
    if (r.matches case final m?) _matches = m;
    if (r.me case final me? when _hello != null) {
      _hello = ApiHelloEvent.fromJson({..._hello!.toJson(), 'me': me.toJson()});
      _pinned = null;
      _folders = null;
      _teams = null;
      _archived = null;
    }
    _reapplySettings();   // (my settings still waiting stay shown over what came)
  }

  void _append(String room, ApiMessage m) => (_msgs[room] ??= []).add(m);

  // ---- the phone's database is the source: writes go there, the screen reads back what changed ----
  Future<void> _writes = Future.value();

  /// on their way into the database: still shown while a room is read back
  final _unstored = <String>{};

  /// keep messages on the phone (in order: one write after the other); the change comes back through
  /// [_storedChanged]
  Future<void> _store(List<ApiMessage> list, {bool changes = false, bool onlyNew = false}) {
    final ids = [for (final m in list) m.id];
    _unstored.addAll(ids);
    final next = _writes.then((_) => _sync.messages.put(list, changes: changes, onlyNew: onlyNew)).whenComplete(() => ids.forEach(_unstored.remove)).catchError((Object e) {
      _log.warn('chat: message not kept', e);
      // (not kept: shown anyway, so nothing is lost on screen)
      for (final m in list) {
        _putMessage(m, store: false);
      }
      _changed();
    });
    _writes = next;
    return next;
  }

  /// [_store], then wait until the screen's copy is read back (for a caller that shows the result itself)
  Future<void> _storeAndShow(List<ApiMessage> list) async {
    await _store(list);
    await _reloadRun;
  }

  /// messages gone from the phone for good (their time came, or deleted): off the screen at once
  void _erased(OcErased e) {
    _pins.updateAll((_, list) => [for (final m in list) if (!e.ids.contains(m.id)) m]);
    for (final list in _msgs.values) {
      list.removeWhere((m) => e.ids.contains(m.id));
    }
    _changed();
  }

  final _dirty = <String>{};
  bool _reloading = false;
  Future<void> _reloadRun = Future.value();

  void _storedChanged(Set<String> rooms) {
    if (!_keeps || uid == null) return;
    _dirty.addAll(rooms);
    if (!_reloading) _reloadRun = _reload();
  }

  /// Read the changed rooms again from the database: what the screen holds (from its oldest message on, else the
  /// newest 100), deleted-for-me left out, my messages still on their way kept, my changes still waiting put back.
  Future<void> _reload() async {
    _reloading = true;
    try {
      while (_dirty.isNotEmpty) {
        final batch = Set.of(_dirty);
        _dirty.clear();
        for (final server in batch) {
          final room = OcRoomIds.app(server, uid: uid, staff: staff);
          if (room == null) continue;
          // the team: a help chat not opened yet keeps only its summary (thread event)
          if (staff && OcRoomIds.supUid(room) != null && !_msgs.containsKey(room)) continue;
          final before = (_msgs[room] ?? const <ApiMessage>[]).where((m) => !m.id.startsWith('local-'));
          final since = before.isEmpty ? null : _oldest(before);
          final stored = await _sync.messages.inRoom(server, since: since);
          // (merged with what the screen holds now: it may have changed while the database answered)
          final shown = _msgs[room] ?? const <ApiMessage>[];
          final ids = {for (final m in stored) m.id}, clients = {for (final m in stored) ?m.clientId};
          final list = _inOrder([for (final m in stored) if (!_deletedForMe.contains(m.id)) m]);
          for (final m in shown) {
            if (m.id.startsWith('local-') && !clients.contains(m.clientId)) _insertByTime(list, m);
            // (older than the screen's first: never asked here, keep it)
            if (!m.id.startsWith('local-') && !ids.contains(m.id) && ((since != null && m.ts < since) || _unstored.contains(m.id))) _insertByTime(list, m);
          }
          _msgs[room] = list;
        }
        for (final q in _pendingChanges.values) {
          if (q.kind != OcOutboxKind.setting) _applyChange(q, notify: false);
        }
        _changed();
        _wantArrived();
      }
    } catch (e) {
      _log.warn('chat: messages not read from the phone', e);
    } finally {
      _reloading = false;
    }
  }

  /// a new or changed message: replace it (same id or clientId), remove it when deleted, else add it in time order
  /// [store]: also in the phone's database (not when it comes from there); [onlyNew]: keep the copy shown
  void _putMessage(ApiMessage m, {bool store = true, bool onlyNew = false}) {
    if (store && _keeps) {
      unawaited(_sync.messages.put([m]).catchError((Object e) {
        _log.warn('chat: message not kept', e);
      }));
    }
    if (_deletedForMe.contains(m.id)) return;   // deleted for me
    final room = OcRoomIds.app(m.room, uid: uid, staff: staff);
    if (room == null) return;
    // the team: a help chat not opened yet keeps only its summary (thread event)
    if (staff && OcRoomIds.supUid(room) != null && !_msgs.containsKey(room)) return;
    final list = _msgs[room] ??= [];
    final i = list.indexWhere((x) => x.id == m.id || (m.clientId != null && x.clientId == m.clientId));
    if (m.deleted == true) {
      if (i >= 0) list.removeAt(i);
      return;
    }
    if (i >= 0) {
      if (onlyNew || !_newer(m, list[i])) return;
      list[i] = keepDates(list[i], m);   // (it never moves)
    } else {
      _insertByTime(list, m);
    }
    _reapply(m.id);
  }

  /// Two copies of one message (same id) meet (stream, sync, history, hello, the phone): [incoming] wins unless the
  /// shown one is newer by the server's change stamp (`up`). Without a stamp on both, the incoming one wins (the
  /// server's latest answer). My own changes still on their way are applied again on top ([_reapply]).
  static bool _newer(ApiMessage incoming, ApiMessage shown) {
    final a = incoming.up, b = shown.up;
    return a == null || b == null || a >= b;
  }

  /// changes of mine to this message still in the send queue (react, edit), by clientId
  final _pendingChanges = <String, OcQueued>{};

  void _reapply(String id) {
    for (final q in _pendingChanges.values) {
      if (q.payload['id'] == id) _applyChange(q, notify: false);
    }
  }

  /// messages deleted for me (this phone)
  Set<String> _deletedForMe = {};

  void _putReceipt(ApiReceipt r) {
    final room = OcRoomIds.app(r.room, uid: uid, staff: staff);
    if (room != null) (_receipts[room] ??= {})[r.reader] = r;
  }

  void _mergeProfiles(Map<String, ApiProfile>? p) {
    if (p != null) profiles.addAll(p);
  }

  /// A group or a membership changed (`groups` event): ask for the list again; messages only for new rooms.
  Future<void> refreshGroups() async {
    if (!ready || fromKept) return;
    try {
      final have = [for (final k in _msgs.keys) ?OcRoomIds.groupId(k)];
      final r = await locator<ApiService>().api.groups(ApiGroupsInput(have: have));
      _mergeProfiles(r.profiles);
      final before = {for (final g in groups) g.id: g.members};
      groups = r.groups;
      // encrypted groups whose members changed: the sender key goes to newcomers, a new one when someone left
      for (final g in r.groups) {
        if (g.e2ee == true && before[g.id] != g.members) _e2ee.membersChanged(OcRoomIds.group(g.id));
      }
      if (_keeps) {
        for (final id in r.gMsgs.keys) {
          _msgs[OcRoomIds.group(id)] ??= [];
        }
        await _storeAndShow([for (final l in r.gMsgs.values) ...l]);
      } else {
        r.gMsgs.forEach((id, list) => _msgs[OcRoomIds.group(id)] = List.of(list));
      }
      // rooms I can't read any more: forget their messages
      final readable = {for (final g in r.groups) if (g.canRead) OcRoomIds.group(g.id)};
      _msgs.removeWhere((k, _) => OcRoomIds.groupId(k) != null && !readable.contains(k));
      _rememberSoon();
      _changed();
    } catch (e) {
      _log.warn('chat: groups not refreshed', e);
    }
  }

  // ---- people ----
  /// a person's id on a connection (guests: null)
  String? _peerId(ApiPeer p) => p.by ?? p.presence.uid;
  bool _isMe(ApiPeer p) => p.c == _hello?.conn;

  /// online people (not me), each once
  Set<String> get onlineIds => {for (final p in _peers.values) if (!_isMe(p)) ?_peerId(p), ..._leaving.keys}..remove(uid);

  /// whose last connection just went: still online for [stays]
  final _leaving = <String, Timer>{};
  static Duration stays = OcLimits.onlineStays;

  void _left(ApiPeer p) {
    final id = _peerId(p);
    if (id == null || stays == Duration.zero || _peers.values.any((x) => _peerId(x) == id)) return;
    _leaving.remove(id)?.cancel();
    _leaving[id] = Timer(stays, () {
      _leaving.remove(id);
      _changed();
    });
  }

  void _noneLeaving() {
    for (final t in _leaving.values) {
      t.cancel();
    }
    _leaving.clear();
  }

  /// connected guests (no account)
  int get guestsOnline => _peers.values.where((p) => !_isMe(p) && _peerId(p) == null).length;

  bool isOnline(String? person) => person != null && onlineIds.contains(person);

  /// people with this room on screen now (me excluded)
  int hereCount(String room) => {for (final p in _peers.values) if (!_isMe(p) && p.presence.room == room) _peerId(p) ?? p.c}.length;

  /// who has this room on screen now (members' ids, me excluded)
  Set<String> hereIds(String room) => {for (final p in _peers.values) if (!_isMe(p) && p.presence.room == room) ?_peerId(p)};

  /// people typing in this room (their ids; the other side of a one-to-one chat names it from their side)
  List<String> typers(String room) {
    final out = <String>[];
    for (final p in _peers.values) {
      if (_isMe(p) || !p.presence.typing) continue;
      final r = p.presence.room, who = _peerId(p);
      final match = room == OcRoomIds.support
          ? r == OcRoomIds.sup(uid ?? '')
          : OcRoomIds.supUid(room) != null
              ? r == OcRoomIds.support && who == OcRoomIds.supUid(room)
              : OcRoomIds.pmUid(room) != null
                  ? r == OcRoomIds.pm(uid ?? '') && who == OcRoomIds.pmUid(room)
                  : r == room;
      if (match && who != uid) out.add(who ?? p.c);
    }
    return out;
  }

  /// a person's own name, also mine (member lists: "Ana Test" with "You" in the role line)
  String realName(String id) => id == uid ? (profiles[id]?.name ?? me?.name ?? nameOf(id)) : nameOf(id);

  /// what [who] answered to the questions of a group that show as a badge, as I may see them (the server leaves out those
  /// for its admins only when I'm not one)
  List<String> badgesOf(String? room, String? who) => room == null || who == null ? const [] : groupOf(room)?.badges?[who] ?? const [];

  /// a person's name: me → "You", unknown → asked from the server (shown as "…" meanwhile)
  String nameOf(String? id) {
    if (id == null) return _config.t('chat.guest');
    if (id == uid) return _config.t('chat.you');
    final p = profiles[id] ?? (agent?.uid == id ? agent?.profile : null);
    if (p != null) return p.name;
    if (_gone.contains(id)) return _config.t('app.deletedAccount');
    _askName(id);
    return '…';
  }

  final _asked = <String>{};
  Timer? _askTimer;
  /// ids the server has no profile for: deleted accounts
  final _gone = <String>{};

  void _askName(String id) {
    if (!_asked.add(id)) return;
    _askTimer?.cancel();
    _askTimer = Timer(const Duration(milliseconds: 80), () async {
      final ids = _asked.where((x) => !profiles.containsKey(x)).take(200).toList();
      if (ids.isEmpty || fromKept) return;
      try {
        final r = await locator<ApiService>().api.profiles(ApiProfilesInput(ids: ids));
        _mergeProfiles(r.profiles);
        _gone.addAll(ids.where((x) => !r.profiles.containsKey(x)));   // no such account any more (J5)
        _changed();
      } catch (e) {
        _log.warn('chat: names not loaded', e);
      }
    });
  }

  /// private-chat requests waiting for my answer (B4), newest first
  List<ApiPmRel> get requests => rels.values.where((r) => r.status == ApiPmRelStatus.pendingIn).toList()..sort((a, b) => (b.at ?? 0).compareTo(a.at ?? 0));

  /// my relation with [person] (D1)
  OcRelation relationOf(String person) {
    if (person == uid) return OcRelation.me;
    if (guest) return OcRelation.signedOut;
    final p = profiles[person];
    if (p?.staff == true) return OcRelation.team;
    switch (rels[person]?.status) {
      case ApiPmRelStatus.accepted:
        return OcRelation.chatting;
      case ApiPmRelStatus.pendingOut:
        return OcRelation.sent;
      case ApiPmRelStatus.pendingIn:
        return OcRelation.received;
      case ApiPmRelStatus.blocked:
        return OcRelation.blocked;
      default:
        break;
    }
    if (!canEdit && !(perms?.privateChats ?? false)) return OcRelation.cantPm;
    return switch (p?.pm) { ApiProfilePm.nobody => OcRelation.closed, ApiProfilePm.everyone => OcRelation.open, _ => OcRelation.askFirst };
  }

  /// Groups and channels I'm invited to whose invitation is in no chat on this phone: from someone I don't chat with, or its
  /// message is gone. They wait with the requests.
  List<ApiGroup> get invites {
    final all = [for (final g in groups) if (OcJoined.invited(g)) g];
    if (all.isEmpty) return all;
    final told = {
      for (final room in [OcRoomIds.support, for (final x in contacts) OcRoomIds.pm(x)])
        for (final m in messages(room)) if (m.by != uid && m.deleted != true) ?m.invite?.id,
    };
    return [for (final g in all) if (!told.contains(g.id)) g];
  }

  /// requests I sent, newest first
  List<ApiPmRel> get sentRequests => rels.values.where((r) => r.status == ApiPmRelStatus.pendingOut).toList()..sort((a, b) => (b.at ?? 0).compareTo(a.at ?? 0));

  /// people I blocked
  List<ApiPmRel> get blockedPeople => rels.values.where((r) => r.status == ApiPmRelStatus.blocked).toList();

  /// Ask [person] for a private chat (D2). Someone who takes anyone: the chat opens at once. The relation is kept
  /// here right away; the stream confirms it.
  Future<ApiPmRelStatus> requestChat(String person, {String? note}) async {
    final clean = note?.trim();
    final r = await locator<ApiService>().api.chatRequest(ApiChatRequestInput(to: person, note: clean == null || clean.isEmpty ? null : clean));
    final status = r.status == ApiChatRequestResultStatus.accepted ? ApiPmRelStatus.accepted : ApiPmRelStatus.pendingOut;
    rels[person] = ApiPmRel(uid: person, status: status, note: clean, at: DateTime.now().millisecondsSinceEpoch);
    _changed();
    return status;
  }

  /// answer a request (accept / decline / block); the stream then sends the new relation
  Future<void> respond(String person, ApiChatRespondInputAction action) async {
    await locator<ApiService>().api.chatRespond(ApiChatRespondInput(uid: person, action: action));
    switch (action) {
      case ApiChatRespondInputAction.accept:
        rels[person] = ApiPmRel(uid: person, status: ApiPmRelStatus.accepted, at: rels[person]?.at);
      case ApiChatRespondInputAction.block:
        rels[person] = ApiPmRel(uid: person, status: ApiPmRelStatus.blocked, at: DateTime.now().millisecondsSinceEpoch);
      default:
        rels.remove(person);   // declined, cancelled, unblocked: no relation
    }
    _changed();
  }

  // ---- the list ----
  /// every conversation I can see (B1), not sorted
  List<OcRoom> get rooms {
    if (!ready) return const [];
    final list = <OcRoom>[];
    if (!guest) {
      if (canEdit) {
        final ids = threads.keys.toList()..sort((a, b) => threads[b]!.lastTs.compareTo(threads[a]!.lastTs));
        for (final m in ids) {
          list.add(OcRoom(id: OcRoomIds.sup(m), kind: OcRoomKind.sup, title: nameOf(m), uid: m));
        }
      } else {
        list.add(OcRoom(id: OcRoomIds.support, kind: OcRoomKind.support, title: _agentName, uid: agent?.uid));
        for (final r in rels.values) {
          if (r.status != ApiPmRelStatus.accepted && r.status != ApiPmRelStatus.pendingOut) continue;
          list.add(OcRoom(id: OcRoomIds.pm(r.uid), kind: OcRoomKind.pm, title: nameOf(r.uid), uid: r.uid, pendingOut: r.status == ApiPmRelStatus.pendingOut));
        }
      }
    }
    list.add(OcRoom(id: OcRoomIds.lounge, kind: OcRoomKind.lounge, title: _config.t('chat.lounge')));
    for (final g in groups) {
      list.add(OcRoom(id: OcRoomIds.group(g.id), kind: OcRoomKind.group, title: g.name, group: g));
    }
    for (final m in OcFeatures.matchRooms ? matches : const <ApiMatch>[]) {
      list.add(OcRoom(id: m.id, kind: OcRoomKind.match, title: _config.t('chat.matchTitle', {'home': m.home, 'away': m.away}), match: m));
    }
    return list;
  }

  /// the help chat's name: the app's own words ("TalkBie team"). The server's `agentName` is the website's team.
  String get _agentName => _config.t('chat.agentDefault');

  bool _inTab(OcRoom r, OcRoomFilter f, bool unread) => switch (f) {
        OcRoomFilter.all => !r.isMatch,
        OcRoomFilter.matches => r.isMatch,
        OcRoomFilter.live => r.isMatch && r.live,
        OcRoomFilter.upcoming => r.isMatch && r.match!.status == ApiMatchStatus.upcoming,
        OcRoomFilter.groups => r.kind == OcRoomKind.group,
        OcRoomFilter.unread => unread,
      };

  /// The rows of a tab, in the list's order: help chat, lounge, (live matches), then newest activity first.
  List<OcRoomRow> rows(OcRoomFilter filter) {
    final all = [for (final r in rooms) row(r)];
    final hidden = archived, pins = pinned;
    // (public groups and channels I'm not in are under Find channels / Find groups, not on my lists)
    // (nor those I'm invited to: the invitation is a message from who sent it, or waits with the requests)
    bool mine(OcRoom r) => r.group == null || OcJoined.of(r.group!) && !OcJoined.invited(r.group!);
    final list = [for (var i = 0; i < all.length; i++) if (!hidden.contains(all[i].room.id) && mine(all[i].room) && _inTab(all[i].room, filter, all[i].isUnread)) (all[i], i)];
    // my pins first (newest pin on top), then help chat, lounge, live matches, the rest
    int rank(OcRoom r) {
      final pin = pins.indexOf(r.id);
      if (pin >= 0) return pin - 10;
      // (match rooms: my teams' live matches, then other live ones, then my teams', then the rest)
      final mine = r.isMatch && follows(r.match!);
      return r.kind == OcRoomKind.support ? 0 : r.kind == OcRoomKind.lounge ? 1 : r.live ? (mine ? 2 : 3) : mine ? 4 : 5;
    }
    list.sort((a, b) {
      final k = rank(a.$1.room) - rank(b.$1.room);
      if (k != 0) return k;
      final t = b.$1.ts.compareTo(a.$1.ts);
      return t != 0 ? t : a.$2 - b.$2;
    });
    return [for (final x in list) x.$1];
  }

  // ---- avatars of chats and people (chat list, conversation header, archive, forward) ----
  /// the name an avatar takes its initials from: mine is my real name, not "You"
  String avatarName(String id) => profiles[id]?.name ?? nameOf(id);

  OcRoomPicture personPicture(String id) {
    final p = profiles[id];
    return (name: nameOf(id), gradient: p?.gradient ?? p?.color, photo: _file(p?.avatarUrl), online: isOnline(id));
  }

  /// what the chat [room] is called, for a page about it ('' when it isn't one of mine)
  String titleOf(String room) => groupOf(room)?.name ?? rooms.where((x) => x.id == room).firstOrNull?.title ?? '';

  OcRoomPicture roomPicture(OcRoom r) => switch (r.kind) {
        OcRoomKind.pm || OcRoomKind.sup => personPicture(r.uid!),
        OcRoomKind.support => (name: r.title, gradient: agent?.profile.gradient, photo: _file(agent?.profile.avatarUrl), online: isOnline(r.uid)),
        OcRoomKind.group => (name: r.title, gradient: r.group!.gradient, photo: _file(r.group!.photo), online: false),
        OcRoomKind.lounge || OcRoomKind.match => (name: r.title, gradient: null, photo: null, online: false),
      };

  /// the pictures the home shows when it opens: mine, then those of the first [chats] chats
  Set<String> homePictures(int chats) => {
        if (uid case final me?) ?personPicture(me).photo,
        for (final r in rows(OcRoomFilter.all).take(chats)) ?roomPicture(r.room).photo,
      };

  String? _file(String? url) => url == null || url.isEmpty ? null : locator<ApiService>().fileUrl(url);

  // ---- B6 pinned and archived chats (kept on the account: `hello.me`, `chat-prefs`) ----
  List<String>? _pinned;
  Set<String>? _archived;
  static const maxPins = 5;
  List<String> get pinned => _pinned ?? me?.pinned ?? const [];
  Set<String> get archived => _archived ?? {...?me?.archived};
  bool isPinned(String room) => pinned.contains(room);
  bool isArchived(String room) => archived.contains(room);

  /// match rooms come and go with the board: they are not pinned or archived
  bool canFile(OcRoom r) => !guest && !staff && !r.isMatch;

  Future<void> setPin(String room, bool on) => _prefs({'room': room, 'pin': on});
  Future<void> setArchive(String room, bool on) => _prefs({'room': room, 'archive': on});

  Future<void> _prefs(Map<String, Object?> body) async {
    final before = {'pinned': pinned, 'archived': archived.toList()};
    _applyPrefs(body);
    _changed();
    await _setting('chat-prefs', body, before);
  }

  /// the server's rules (chat-prefs): a pin goes on top and takes the chat out of the archive, and the reverse
  void _applyPrefs(Map<String, Object?> b) {
    final room = b['room'] as String;
    var p = [...pinned], a = [...archived];
    if (b['pin'] case final bool on) {
      p.remove(room);
      if (on) {
        p = [room, ...p];
        a.remove(room);
      }
    }
    if (b['archive'] case final bool on) {
      a.remove(room);
      if (on) {
        a = [room, ...a];
        p.remove(room);
      }
    }
    _pinned = p;
    _archived = a.toSet();
  }

  // ---- J1 the teams I follow (on the account: `hello.me.teams`, `my-teams`): their matches come first ----
  List<String>? _teams;
  List<String> get myTeams => _teams ?? me?.teams ?? const [];
  bool follows(ApiMatch m) => myTeams.contains(m.home) || myTeams.contains(m.away);

  Future<void> setMyTeams(List<String> teams) async {
    final before = {'teams': myTeams};
    _teams = List.of(teams);
    _changed();
    await _setting('my-teams', {'teams': teams}, before, whole: true);
  }

  // ---- I6 chat folders (kept on the account: `hello.me.folders`, `chat-folders`) ----
  List<ApiFolder>? _folders;
  static const maxFolders = 10;
  List<ApiFolder> get folders => _folders ?? me?.folders ?? const [];

  /// the folder a chat is in (one at most here)
  ApiFolder? folderOf(String room) => folders.where((f) => f.rooms.contains(room)).firstOrNull;

  /// the rows of a folder: its pins first, then newest activity (archived chats stay out)
  List<OcRoomRow> folderRows(String folderId) {
    final f = folders.where((x) => x.id == folderId).firstOrNull;
    if (f == null) return const [];
    final ids = f.rooms.toSet();
    final all = [...rows(OcRoomFilter.all), ...rows(OcRoomFilter.matches)];
    return [for (final r in all) if (ids.contains(r.room.id)) r];
  }

  Future<void> _saveFolders(List<ApiFolder> list) async {
    final before = {'folders': [for (final f in folders) f.toJson()]};
    _folders = list;
    _changed();
    await _setting('chat-folders', {'folders': [for (final f in list) {'id': f.id, 'name': f.name, 'rooms': f.rooms}]}, before, whole: true);
  }

  /// a new folder (with this chat in it, if given); its id
  Future<String> createFolder(String name, {String? room}) async {
    final id = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    await _saveFolders([
      for (final f in folders) room == null ? f : ApiFolder(id: f.id, name: f.name, rooms: [for (final x in f.rooms) if (x != room) x]),
      ApiFolder(id: id, name: name.trim(), rooms: [?room]),
    ]);
    return id;
  }

  /// put a chat in a folder (out of any other); null = out of its folder
  Future<void> moveToFolder(String room, String? folderId) => _saveFolders([
        for (final f in folders) ApiFolder(id: f.id, name: f.name, rooms: [for (final x in f.rooms) if (x != room) x, if (f.id == folderId) room]),
      ]);

  Future<void> renameFolder(String folderId, String name) => _saveFolders([for (final f in folders) f.id == folderId ? ApiFolder(id: f.id, name: name.trim(), rooms: f.rooms) : f]);

  /// the folder goes; its chats stay in All
  Future<void> deleteFolder(String folderId) => _saveFolders([for (final f in folders) if (f.id != folderId) f]);

  /// the archive, newest activity first
  List<OcRoomRow> archivedRows() {
    final out = [for (final r in rooms) if (archived.contains(r.id)) row(r)];
    out.sort((a, b) => b.ts.compareTo(a.ts));
    return out;
  }

  /// unread messages in match rooms (the Matches tab's badge)
  int get matchUnread => rooms.where((r) => r.isMatch).fold(0, (n, r) => n + unread(r.id));

  /// what waits for me in the Chats tab, for its badge: chats with something new (not the muted or archived ones, nor
  /// channels, which are in Updates), and people and groups waiting for my answer
  int get waiting {
    final hidden = archived;
    bool mine(OcRoom r) => !r.isMatch && !r.channel && (r.group == null || OcJoined.of(r.group!) && !OcJoined.invited(r.group!));
    return requests.length + invites.length + rooms.where((r) => mine(r) && !hidden.contains(r.id) && !mutedRooms.contains(r.id) && (unread(r.id) > 0 || _marks.isUnread(r.id))).length;
  }

  /// live matches (the Live tab's count)
  int get liveCount => matches.where((m) => m.status == ApiMatchStatus.live).length;

  /// messages from others after the last one I saw (match events don't count)
  int unread(String room) {
    final seen = _seen[room] ?? 0;
    return messages(room).where((m) => m.ts > seen && m.by != uid && !ocIsLine(m)).length;
  }

  /// "Mark as unread": a dot on the chat until I open it (on my phones only; the other side sees nothing)
  Future<void> markUnread(String room) {
    _mine.note('unread', room, true);
    return _marks.setUnread(room, true);
  }

  DevicesService get _mine => locator<DevicesService>();

  /// I saw this conversation up to its last message
  Future<void> markSeen(String room) async {
    if (_marks.isUnread(room)) _mine.note('unread', room, false);
    unawaited(_marks.setUnread(room, false));
    final list = messages(room);
    final last = list.isEmpty ? threads[OcRoomIds.supUid(room) ?? '']?.lastTs : _newest(list);
    if (last == null || (_seen[room] ?? 0) >= last) return;
    _seen[room] = last;
    _mine.note('seen', room, last);
    _changed();
    await _storage.write(OcStorageKeys.seen + (uid ?? 'guest'), jsonEncode(_seen));
  }

  /// One row: preview line (first that applies: typing · latest reaction · group not readable · waiting · event ·
  /// last message · hint), time, unread, my tick (as the website, API §12).
  OcRoomRow row(OcRoom r) {
    final msgs = messages(r.id);
    var last = msgs.isEmpty ? null : msgs.last;
    // (a cleared chat stays where it was in the list)
    final cleared = _clearedTo(r.id);
    var ts = last == null ? cleared : timeOf(last), unreadN = unread(r.id);
    final marked = _marks.isUnread(r.id);
    String? threadText;
    if (last == null && r.kind == OcRoomKind.sup) {
      final th = threads[r.uid];
      if (th != null && th.lastTs > cleared) {
        ts = th.lastTs;
        threadText = th.lastText.isNotEmpty ? th.lastText : th.photo == true ? _config.t('chat.photo') : th.voice == true ? _config.t('chat.voice') : '';
        if (th.lastTs > (_seen[r.id] ?? 0) && th.lastBy != uid) unreadN = 1;
      }
    }
    final typing = typers(r.id);
    final reaction = typing.isEmpty ? _lastReaction(msgs, last) : null;
    final online = r.isPerson ? isOnline(r.uid) : false;
    final muted = mutedRooms.contains(r.id);
    final here = r.isPerson ? 0 : hereCount(r.id);
    String t(String k, [Map<String, Object> v = const {}]) => _config.t(k, v);

    if (r.pendingOut) return OcRoomRow(room: r, preview: t('pm.waitingShort'), previewKind: OcPreviewKind.hint, ts: ts, online: online);
    final g = r.group;
    if (g != null && (!g.canRead || g.status == ApiGroupStatus.invited)) {
      final invited = g.status == ApiGroupStatus.invited;
      final text = invited ? t('groups.invitedShort') : g.status == ApiGroupStatus.requested ? t('groups.requestedShort') : (g.description.isNotEmpty ? g.description : locator<ConfigService>().roomText(g.kind, 'groups.membersOnly'));
      return OcRoomRow(room: r, preview: text, previewKind: invited ? OcPreviewKind.invite : OcPreviewKind.hint, ts: ts, muted: muted, here: here);
    }
    if (typing.isNotEmpty) {
      final text = typing.length == 1 ? t('chat.isTyping', {'name': nameOf(typing.first)}) : t('chat.peopleTyping', {'n': typing.length});
      return OcRoomRow(room: r, preview: text, previewKind: OcPreviewKind.typing, ts: ts, unread: unreadN, marked: marked, online: online, muted: muted, here: here);
    }
    if (draftOf(r.id) case final d when d.isNotEmpty) {
      return OcRoomRow(room: r, preview: d.trim().replaceAll('\n', ' '), previewKind: OcPreviewKind.draft, ts: ts, unread: unreadN, marked: marked, online: online, muted: muted, here: here);
    }
    if (reaction != null) {
      // (the chat stays where its last message puts it: a reaction is not a new message)
      return OcRoomRow(room: r, preview: _reactionLine(reaction, r), ts: ts, unread: unreadN, marked: marked, online: online, muted: muted, here: here);
    }
    String preview;
    var kind = OcPreviewKind.normal;
    OcTick? tick;
    if (threadText != null) {
      preview = threadText;
    } else if (last == null) {
      kind = OcPreviewKind.hint;
      preview = switch (r.kind) {
        OcRoomKind.group => g!.description.isNotEmpty ? g.description : locator<ConfigService>().roomText(g.kind, g.members == 1 ? 'groups.sub1' : 'groups.sub', {'kind': t('groups.kind.${g.kind.wire}'), 'n': g.members}),
        OcRoomKind.support => t('chat.agentHint'),
        OcRoomKind.pm || OcRoomKind.sup => t('chat.noMessages'),
        OcRoomKind.lounge => t('chat.loungeHint'),
        OcRoomKind.match => r.match!.status == ApiMatchStatus.upcoming ? t('chat.starts', {'time': kickoff(r.match!)}) : (r.match!.league ?? t('chat.eventRoom')),
      };
    } else if (shielded(r.id) && spoiler(last)) {
      kind = OcPreviewKind.hint;
      preview = t('app.shieldHidden');
    } else if (ocIsLine(last)) {
      preview = messagePreview(last);
    } else if (unopened(last) case final why?) {
      kind = OcPreviewKind.hint;
      preview = why == OcUnopened.opening ? '' : messagePreview(last);   // (a moment: no words that come and go)
    } else {
      final text = messagePreview(last);
      if (last.by == uid) {
        preview = t('chat.lastByYou', {'text': text});
        tick = tickOf(r.id, last);
      } else {
        preview = r.isPerson ? text : t('chat.lastBy', {'name': nameOf(last.by), 'text': text});
      }
    }
    return OcRoomRow(room: r, preview: preview, previewKind: kind, ts: ts, unread: unreadN, marked: marked, tick: tick, online: online, muted: muted, here: here);
  }

  // ---- drafts: what I wrote in a chat and didn't send (this phone) ----
  String draftOf(String room) => _marks.draft(room);
  Future<void> setDraft(String room, String text) async {
    if (_keeps) await _marks.setDraft(room, text);
  }

  // ---- clear a chat: its messages go from this phone, nobody else's ----
  /// something to clear there
  bool canClear(String room) => _keeps && _lastOf(room) > _clearedTo(room);

  /// the time of the newest message the server has given of [room] (0: none)
  int _lastOf(String room) {
    final list = messages(room).where((m) => !m.id.startsWith('local-'));
    final th = threads[OcRoomIds.supUid(room) ?? '']?.lastTs ?? 0;
    final last = list.isEmpty ? 0 : _newest(list);
    return last > th ? last : th;
  }

  /// Everything up to now leaves this phone and doesn't come back; the others keep theirs, and so do my saved
  /// messages. A message of mine still on its way stays.
  Future<void> clearChat(String room) async {
    final to = _lastOf(room);
    if (to == 0) return;
    await markSeen(room);
    _mine.note('clear', room, to);
    await _clearTo(room, to);
  }

  Future<void> _clearTo(String room, int to) async {
    await savedReady;
    await _marks.clear(OcRoomIds.stored(room, uid: uid), to, keepFiles: savedFiles);
    _msgs[room]?.removeWhere((m) => ocCleared(m, to));
    _changed();
  }

  // ---- pinned messages: at the top of a chat, for everyone in it ----
  static const maxPinnedMessages = 3;

  /// what the server said is pinned in the chats opened here: a pinned message may be older than what the phone holds
  final _pins = <String, List<ApiMessage>>{};

  /// the pinned messages of [room], newest pin first
  List<ApiMessage> pinnedMessages(String room) {
    final to = _clearedTo(room);
    final byId = {for (final m in _pins[room] ?? const <ApiMessage>[]) m.id: m};
    for (final m in messages(room)) {
      final had = byId[m.id];
      if (had != null && !_newer(m, had)) continue;
      m.pin == null ? byId.remove(m.id) : byId[m.id] = m;
    }
    final since = _since(room);
    final out = [for (final m in byId.values) if (!_deletedForMe.contains(m.id) && (since == 0 || !_beforeMe(m, since)) && !ocCleared(m, to) && !ocExpired(m) && !hidesAuthor(room, m.by)) _e2ee.show(m)]
      ..sort((a, b) => b.pin!.compareTo(a.pin!));
    return out.take(maxPinnedMessages).toList();
  }

  /// when a chat opens: those kept on the phone at once, then the server's
  Future<void> loadPinned(String room) async {
    final kept = KeptAnswerRepository();
    try {
      final raw = _keeps && !_pins.containsKey(room) ? await kept.read('pins:$room') : null;
      if (raw != null) {
        _pins[room] = [for (final x in jsonDecode(raw) as List) ApiMessage.fromJson((x as Map).cast<String, Object?>())];
        _changed();
      }
      if (fromKept) return;
      final r = await locator<ApiService>().api.pins(ApiPinsInput(room: room));
      _mergeProfiles(r.profiles);
      _pins[room] = r.list;
      _changed();
      if (_keeps) await kept.write('pins:$room', jsonEncode([for (final m in r.list) m.toJson()]));
    } catch (e) {
      _log.warn('chat: pinned messages not loaded', e);
    }
  }

  /// a message came again: pinned, taken down, or changed
  void _notePinned(ApiMessage m) {
    final room = OcRoomIds.app(m.room, uid: uid, staff: staff);
    final list = _pins[room];
    if (list == null) return;
    _pins[room!] = [for (final x in list) if (x.id != m.id) x, if (m.pin != null && m.deleted != true) m];
  }

  /// who may pin: both people of a private chat, me in my help chat, a group's admins, the team (the server checks)
  bool canPinIn(String room) =>
      !guest && (canEdit || room == OcRoomIds.support || rels[OcRoomIds.pmUid(room)]?.status == ApiPmRelStatus.accepted || groupOf(room)?.isAdmin == true);

  /// Pin [m] or take it down: shown at once, waits in the send queue while offline. A 4th takes the oldest's place.
  Future<void> setPinned(ApiMessage m, bool on) async {
    final at = DateTime.now().millisecondsSinceEpoch;
    _showPinned(m, on ? at : null);
    await _change(OcOutboxKind.pin, m, {'id': m.id, 'on': on, 'at': at});
  }

  void _showPinned(ApiMessage m, int? at, {bool notify = true}) {
    _notePinned(ApiMessage.fromJson({...m.toJson(), 'pin': at}));
    _replace(m, {'pin': at}, notify: notify);
  }

  // ---- a link's preview ----
  /// whether I may send links in [room]: in a private chat once it is accepted, in a group or channel as its admin or when it
  /// lets everyone; the team everywhere. (`links` missing: a server from before, which takes none in groups.)
  bool mayLink(String room) {
    if (canEdit) return true;
    final g = groupOf(room);
    if (g != null) return g.links != null && (g.isAdmin || g.links == ApiGroupPost.everyone);
    return rels[OcRoomIds.pmUid(room)]?.status == ApiPmRelStatus.accepted;
  }

  /// why not
  String linkRule(String room) => groupOf(room)?.kind == ApiGroupKind.group ? 'rule.linksAdmins' : 'rule.noLinks';

  /// addresses the server knows as dangerous (found when their preview was asked): they aren't sent, also not in an
  /// encrypted chat, where only this phone can refuse them
  final _unsafe = <String>{};
  bool isUnsafe(String url) => _unsafe.contains('${OcLinks.uri(url)}');

  /// the preview of [url] (as it was written), fetched by the server; null: none
  Future<ApiMessagePreview?> linkPreview(String url) async {
    final at = OcLinks.uri(url);
    if (at == null) return null;
    final r = await locator<ApiService>().api.linkPreview(ApiLinkPreviewInput(url: '$at')), p = r.preview;
    if (r.unsafe == true) _unsafe.add('$at');
    return p == null ? null : ApiMessagePreview.fromJson({...p.toJson(), 'url': '$at'});
  }

  // ---- the goal moment: goals as they come in live ----
  final _goals = StreamController<({String room, ApiMessage message})>.broadcast(sync: true);
  Stream<({String room, ApiMessage message})> get goals => _goals.stream;

  // ---- I5 saved messages (this phone: the server keeps texts encrypted, so it can't hold a copy) ----
  /// kept in the phone's encrypted database (SavedService)
  List<OcSaved> get saved => _saved.all;

  /// they are read from the phone: before anything that depends on what is not saved
  Future<void> get savedReady => uid == null ? _saved.ready : _saved.open(uid!);

  /// the files of encrypted chats that saved messages show, by their digest: they stay on the phone
  Set<String> get savedFiles => {
        for (final x in saved)
          for (final u in [x.message.image?.url, x.message.voice?.url, x.message.video?.url, x.message.doc?.url])
            if (u != null && (u.startsWith('file:') || u.startsWith('sealed:'))) u.split(RegExp('[:/]')).last,
      };

  bool isSaved(String messageId) => saved.any((x) => x.message.id == messageId);

  /// a message that can be kept: sent, not a match event, not locked or expired, and not one that disappears
  bool canSave(ApiMessage m) => !m.id.startsWith('local-') && !ocIsLine(m) && m.locked == null && m.expired == null && m.exp == null && m.once == null && !isCard(m) && unopened(m) == null;

  Future<void> setSaved(String room, ApiMessage m, bool on) async {
    final x = on ? OcSaved(room: room, roomTitle: rooms.where((r) => r.id == room).firstOrNull?.title ?? '', author: nameOf(m.by), message: m, savedAt: DateTime.now().millisecondsSinceEpoch) : null;
    _mine.note('saved', m.id, x?.toJson());
    await savedReady;
    await _saved.set(m.id, x);
  }

  // ---- J4 hide someone's messages in one room (on my phones only, after a report) ----
  Map<String, Set<String>>? _hiddenBy;
  Map<String, Set<String>> get _hidden => _hiddenBy ??= {
        for (final e in (jsonDecode(_storage.read(OcStorageKeys.hiddenBy) ?? '{}') as Map).entries) e.key as String: {for (final x in e.value as List) x as String},
      };

  bool hidesAuthor(String room, String? uid) => uid != null && (_hidden[room]?.contains(uid) ?? false);

  Future<void> hideAuthor(String room, String uid, bool on) {
    _mine.note('by', '$room|$uid', on);
    return _hideAuthor(room, uid, on);
  }

  Future<void> _hideAuthor(String room, String uid, bool on) async {
    final set = _hidden.putIfAbsent(room, () => <String>{});
    on ? set.add(uid) : set.remove(uid);
    notifyListeners();
    await _storage.write(OcStorageKeys.hiddenBy, jsonEncode({for (final e in _hidden.entries) if (e.value.isNotEmpty) e.key: e.value.toList()}));
  }

  // ---- for the backup (BackupService): what only this phone keeps, beside its database ----
  /// saved messages, people I hid in a room, rooms with the spoiler shield, what I have read
  Future<Map<String, Object?>> phoneOnly() async {
    await savedReady;   // (never a backup without them because they weren't read yet)
    return {
      'saved': [for (final x in saved) x.toJson()],
      'hiddenBy': {for (final e in _hidden.entries) if (e.value.isNotEmpty) e.key: e.value.toList()},
      'shield': _shieldRooms.toList(),
      'seen': _seen,
      'marks': _marks.toBackup(),
    };
  }

  /// Add what a backup holds to what this phone has, and leave out the messages deleted for me it brought back.
  Future<void> addPhoneOnly(Map<String, Object?> from) async {
    await savedReady;
    await _saved.add(from['saved'] as List? ?? const []);

    for (final e in (from['hiddenBy'] as Map? ?? const {}).entries) {
      _hidden.putIfAbsent(e.key as String, () => <String>{}).addAll((e.value as List).cast<String>());
    }
    await _storage.write(OcStorageKeys.hiddenBy, jsonEncode({for (final e in _hidden.entries) if (e.value.isNotEmpty) e.key: e.value.toList()}));

    _shieldRooms.addAll((from['shield'] as List? ?? const []).cast<String>());
    await _storage.write(OcStorageKeys.shield, jsonEncode(_shieldRooms.toList()));

    for (final e in (from['seen'] as Map? ?? const {}).entries) {
      final at = (e.value as num).toInt();
      if (at > (_seen[e.key] ?? 0)) _seen[e.key as String] = at;
    }
    await _storage.write(OcStorageKeys.seen + (uid ?? 'guest'), jsonEncode(_seen));

    if (from['marks'] case final Map marks) await _marks.addBackup(marks.cast<String, Object?>());

    _deletedForMe = await _sync.hidden.ids();
    for (final list in _msgs.values) {
      list.removeWhere((m) => _deletedForMe.contains(m.id));
    }
    _changed();
  }

  // ---- J3 spoiler shield (on my phones only) ----
  Set<String>? _shield;
  final _revealed = <String>{};

  Set<String> get _shieldRooms => _shield ??= {
        for (final x in (jsonDecode(_storage.read(OcStorageKeys.shield) ?? '[]') as List)) x as String,
      };

  /// the room's scores and goal words are blurred until tapped
  bool shielded(String room) => _shieldRooms.contains(room);

  Future<void> setShield(String room, bool on) {
    _mine.note('shield', room, on);
    return _setShield(room, on);
  }

  Future<void> _setShield(String room, bool on) async {
    on ? _shieldRooms.add(room) : _shieldRooms.remove(room);
    if (!on) _revealed.clear();
    notifyListeners();
    await _storage.write(OcStorageKeys.shield, jsonEncode(_shieldRooms.toList()));
  }

  /// a score or a goal word: goal and card rows, "2-1", "3:0" (not "20:30"), and the words of `app.spoilerWords` (comma list)
  bool spoiler(ApiMessage m) {
    if (m.ev != null) return true;
    final text = m.text.toLowerCase();
    if (text.isEmpty) return false;
    // "2-1", "2 – 1", "3:0" (not a time: "20:30")
    if (RegExp(r'(^|[^0-9])[0-9]{1,2} ?(?:[-–] ?[0-9]{1,2}|: ?[0-9])([^0-9]|$)').hasMatch(text)) return true;
    final words = _config.t('app.spoilerWords').toLowerCase().split(',').map((w) => w.trim()).where((w) => w.isNotEmpty && w != 'app.spoilerwords');
    return words.any((w) => RegExp('(^|[^\\p{L}])${RegExp.escape(w)}([^\\p{L}]|\$)', unicode: true).hasMatch(text));
  }

  /// blurred in this room now (my own messages never are)
  bool hidden(String room, ApiMessage m) => shielded(room) && m.by != uid && !_revealed.contains(m.id) && spoiler(m);

  void reveal(String messageId) {
    _revealed.add(messageId);
    notifyListeners();
  }

  /// [m] as another message quotes it: what it was, its words, its small picture. My phone sends this along in a sealed
  /// message; in the other chats the server makes the same.
  ApiReplyRef quoteRef(ApiMessage m) {
    final thumb = m.image?.thumb ?? m.video?.thumb;
    final media = m.image != null || m.video != null || m.voice != null || m.expired != null || m.once != null;   // (these have a word of their own: "Photo")
    return ApiReplyRef(
      id: m.id,
      by: m.by,
      text: String.fromCharCodes((m.text.isNotEmpty ? m.text : m.doc?.name ?? (media ? '' : messagePreview(m))).runes.take(140)),
      kind: m.image != null || m.once != null
          ? ApiReplyRefKind.photo
          : m.video != null
          ? ApiReplyRefKind.video
          : m.voice != null
          ? ApiReplyRefKind.voice
          : m.doc != null
          ? ApiReplyRefKind.doc
          : m.expired,
      // (a photo of mine still on its way has the whole picture there: too big for a quote)
      thumb: thumb != null && thumb.length <= 8000 ? thumb : null,
      dur: m.voice?.dur ?? m.video?.dur,
    );
  }

  /// the message [id] as shown, when this phone has it
  ApiMessage? held(String id) {
    final m = _deletedForMe.contains(id) ? null : _find(id);
    return m == null || m.deleted == true || ocExpired(m) ? null : _e2ee.show(m);
  }

  /// the text of a message in one line: its text, else "Photo" / "Voice message · 0:12"
  String messagePreview(ApiMessage m) {
    if (m.ev != null) return eventLine(m.ev!);
    if (m.note != null) return noteLine(m);
    if (m.sys != null) return sysLine(m);
    if (m.once != null) return _config.t('chat.photo');
    if (m.poll != null) return '${_config.t('poll.label')}: ${m.text.replaceAll('\n', ' ')}';
    if (OcPlace.of(m) case final p?) return p.name.isEmpty ? _config.t('place.label') : '${_config.t('place.label')}: ${p.name}';
    if (m.contact != null) return '${_config.t('contact.label')}: ${m.text}';
    if (m.invite case final i?) return '${_config.roomText(i.kind, 'invite.label')}: ${i.name}';
    if (m.gif != null) return _config.t('gif.label');
    if (m.text.isNotEmpty) return m.text.replaceAll('\n', ' ');
    if (m.sticker != null) return _config.t('chat.sticker');
    if (m.call case final c?) {
      // "Missed voice call" when it rang here unanswered, else "Video call · 3:12"
      final video = c.kind == ApiMessageCallKind.video;
      final missed = m.by != uid && (c.status == ApiMessageCallStatus.missed || c.status == ApiMessageCallStatus.cancelled || c.status == ApiMessageCallStatus.busy);
      if (missed) return _config.t(video ? 'calls.push.missedVideo' : 'calls.push.missedVoice');
      final name = _config.t(video ? 'calls.videoCall' : 'calls.voiceCall');
      return (c.duration ?? 0) > 0 ? '$name · ${OcFormat.duration(c.duration!)}' : name;
    }
    final kind = m.image != null || m.expired == ApiReplyRefKind.photo ? 'photo' : m.voice != null || m.expired == ApiReplyRefKind.voice ? 'voice' : m.locked?.kind.wire;
    if (m.video != null || m.expired == ApiReplyRefKind.video) return m.video == null ? _config.t('chat.video') : '${_config.t('chat.video')} · ${OcFormat.duration(m.video!.dur)}';
    if (m.doc != null || m.expired == ApiReplyRefKind.doc) return m.doc?.name ?? _config.t('chat.document');
    if (kind == 'photo') return _config.t('chat.photo');
    if (kind == 'voice') {
      final d = m.voice?.dur;
      return d == null ? _config.t('chat.voice') : '${_config.t('chat.voice')} · ${OcFormat.duration(d)}';
    }
    return '';
  }

  // ---- disappearing messages ----
  /// the times to choose from (seconds; 0: off)
  static const timers = {0: 'timer.off', 86400: 'timer.day', 604800: 'timer.week', 7776000: 'timer.quarter'};

  /// after how long the new messages of [room] disappear (seconds; 0: they stay)
  int timerOf(String room) => rels[OcRoomIds.pmUid(room)]?.timer ?? groupOf(room)?.timer ?? 0;

  /// "24 hours", "Off"
  String timerLabel(int seconds) => _config.t(timers[seconds] ?? 'timer.off');

  /// chats that can have it: an accepted private chat, a group I'm in (not a channel)
  bool hasTimer(String room) {
    if (guest || staff && OcRoomIds.pmUid(room) != null) return false;
    final g = groupOf(room);
    return rels[OcRoomIds.pmUid(room)]?.status == ApiPmRelStatus.accepted || (g != null && g.kind == ApiGroupKind.group && g.status == ApiGroupStatus.member);
  }

  /// who may change it: both people of a private chat, a group's admins
  bool canSetTimer(String room) => hasTimer(room) && (OcRoomIds.pmUid(room) != null || groupOf(room)?.isAdmin == true || groupOf(room)?.isOwner == true);

  /// Change it for everyone in the chat. It waits for the server's answer (a message must never be written believing
  /// it will disappear when it won't): no network or a refusal is thrown, and nothing changes.
  Future<void> setTimer(String room, int seconds) async {
    final now = (await locator<ApiService>().api.chatTimer(ApiChatTimerInput(room: room, seconds: seconds, opId: SyncService.newOpId()))).timer;
    final pm = OcRoomIds.pmUid(room), rel = rels[pm];
    if (rel != null) rels[pm!] = ApiPmRel.fromJson({...rel.toJson(), 'timer': now});
    groups = [for (final g in groups) OcRoomIds.group(g.id) == room ? ApiGroup.fromJson({...g.toJson(), 'timer': now}) : g];
    _rememberSoon();
    _changed();
  }

  /// "Ana turned on disappearing messages. New messages go after 7 days."
  String noteLine(ApiMessage m) {
    final s = m.note!.s, mine = m.by != null && m.by == uid, name = mine ? '' : nameOf(m.by);
    if (m.note!.k == ApiMessageNoteK.call) {
      if (m.note!.live == true) return mine ? _config.t('gcall.startedYou') : _config.t('gcall.started', {'name': name});
      final what = _config.t(m.note!.kind == ApiMessageCallKind.video ? 'gcall.video' : 'gcall.voice');
      return s == 0 ? _config.t('gcall.nobody', {'what': what}) : _config.t('gcall.ended', {'what': what, 'time': OcFormat.duration(s)});
    }
    if (m.note!.k != ApiMessageNoteK.timer) return m.text;   // (a newer server's: its own words)
    if (s == 0) return mine ? _config.t('timer.youStopped') : _config.t('timer.stopped', {'name': name});
    return mine ? _config.t('timer.youOn', {'when': timerLabel(s)}) : _config.t('timer.on', {'name': name, 'when': timerLabel(s)});
  }

  /// "Ben joined, invited by Ana": a line a group or channel writes about itself, with "you" where it is me
  String sysLine(ApiMessage m) {
    final s = m.sys!, mine = m.by != null && m.by == uid, other = s.uid != null && s.uid == uid;
    final kind = groupOf(OcRoomIds.app(m.room, uid: uid, staff: staff) ?? '')?.kind ?? ApiGroupKind.group;
    String own(String key, [Map<String, Object> v = const {}]) => _config.t(mine ? 'sys.you$key' : 'sys.${key[0].toLowerCase()}${key.substring(1)}', {if (!mine) 'name': nameOf(m.by), ...v});
    // two people: the one it is about ([who]) and the one who did it ([by])
    String both(String key, {required String? who, required String? by}) => who == uid
        ? _config.t('sys.you$key', {'by': nameOf(by)})
        : _config.t('sys.${key.toLowerCase()}${by == uid ? 'ByYou' : ''}', {'name': nameOf(who), if (by != uid) 'by': nameOf(by)});
    return switch (s.k) {
      ApiMessageSysK.created => mine ? _config.roomText(kind, 'sys.youCreated') : _config.roomText(kind, 'sys.created', {'name': nameOf(m.by)}),
      ApiMessageSysK.nameValue => own('Name', {'what': s.what ?? ''}),
      ApiMessageSysK.photo => own(s.off == true ? 'PhotoOff' : 'Photo'),
      ApiMessageSysK.about => own('About'),
      ApiMessageSysK.joined => own('Joined'),
      ApiMessageSysK.link => own('Link'),
      ApiMessageSysK.left => own('Left'),
      ApiMessageSysK.invited => both('Invited', who: m.by, by: s.uid),
      ApiMessageSysK.accepted => both('Accepted', who: s.uid, by: m.by),
      ApiMessageSysK.added => both('Added', who: s.uid, by: m.by),
      ApiMessageSysK.removed => both('Removed', who: s.uid, by: m.by),
      ApiMessageSysK.admin when other => _config.t(s.off == true ? 'sys.adminOff' : 'sys.admin'),
      ApiMessageSysK.admin || ApiMessageSysK.unknown => m.text,   // (not for me, or a newer server's: its own words)
    };
  }

  // ---- view-once photos ----
  /// only where the chat is end-to-end encrypted: the server must not be able to see (or keep) the photo
  bool canOnce(String room) => _e2ee.sealedChat(room);

  OcOnceState onceState(ApiMessage m) {
    final once = m.once!;
    if (m.by == uid) return once.by.isEmpty && once.over == true ? OcOnceState.expired : OcOnceState.sent;
    if (once.by.contains(uid)) return OcOnceState.opened;
    if (once.over == true) return OcOnceState.expired;
    return _e2ee.holdsOnce(m) ? OcOnceState.ready : OcOnceState.opened;
  }

  /// open it, the only time it can be (E2eeService.openOnce)
  Future<OcOncePhoto> openOnce(ApiMessage m) => _e2ee.openOnce(m);

  /// "⚽ 23' Saka (Arsenal) · 1–0"
  String eventLine(ApiMatchEvent ev) {
    final icon = switch (ev.k) { ApiMatchEventK.yellow => '🟨', ApiMatchEventK.red || ApiMatchEventK.red2 => '🟥', _ => '⚽' };
    final title = _config.t(ev.off == true ? 'ev.off' : 'ev.${ev.k.wire}');
    final who = ev.player != null ? '${ev.player} (${ev.team})' : '$title · ${ev.team}';
    final score = ev.score != null && ev.score!.length == 2 && ev.off != true ? ' · ${ev.score![0]}–${ev.score![1]}' : '';
    return '$icon ${OcFormat.minute(ev.min, ev.x)} ${ev.off == true ? '$title · ' : ''}$who$score';
  }

  /// kick-off: "20:45" today, else "14 Dec 20:45"
  /// the minute (live), "FT", or the kick-off: under the score on match cards, the room header and the stats
  String matchStatus(ApiMatch m) => switch (m.status) {
        ApiMatchStatus.live => m.minute == null ? (m.ph ?? _config.t('chat.liveTag')) : OcFormat.minute(m.minute!),
        ApiMatchStatus.ft => _config.t('app.ft'),
        _ => kickoff(m),
      };

  String kickoff(ApiMatch m) {
    final d = DateTime.tryParse(m.startsAt ?? '')?.toLocal();
    if (d == null) return _config.t('chat.soon');
    final now = DateTime.now();
    final day = d.year == now.year && d.month == now.month && d.day == now.day;
    return day ? OcFormat.time(d) : '${OcFormat.day(d, now, today: '', yesterday: '')} ${OcFormat.time(d)}';
  }

  /// my message's ticks: one-to-one chats by the other's receipt; groups when everyone else has read it
  OcTick tickOf(String room, ApiMessage m) {
    final pos = _receipts[room] ?? const {};
    if (OcRoomIds.oneToOne(room)) {
      final rc = pos.values.where((x) => x.reader != uid).firstOrNull;
      return rc != null && rc.read >= m.ts ? OcTick.read : rc != null && rc.delivered >= m.ts ? OcTick.delivered : OcTick.sent;
    }
    final g = groups.where((x) => OcRoomIds.group(x.id) == room).firstOrNull;
    if (g == null) return OcTick.sent;
    final others = g.members - (g.status == ApiGroupStatus.member || g.isOwner ? 1 : 0);
    var read = 0;
    var got = false;
    pos.forEach((reader, p) {
      if (reader == uid) return;
      if (p.delivered >= m.ts || p.read >= m.ts) got = true;
      if (p.read >= m.ts) read++;
    });
    return others > 0 && read >= others ? OcTick.read : got ? OcTick.delivered : OcTick.sent;
  }

  /// the reactions offered, in order
  static const reactions = {'love': '❤️', 'like': '👍', 'laugh': '😂', 'wow': '😮', 'sad': '😢', 'pray': '🙏', 'fire': '🔥', 'clap': '👏'};

  /// what any reaction looks like, old ones included ('goal' is no longer offered but still shows on old messages)
  static const reactionEmoji = {...reactions, 'goal': '⚽'};

  /// a reaction's emoji: one of those with a name, or any other as it is
  static String emojiOf(String key) => reactionEmoji[key] ?? key;

  /// what the server keeps [emoji] under (the same one is counted once, picked in the row or among all of them)
  static String reactionKey(String emoji) {
    String plain(String e) => e.replaceAll('\uFE0F', '');
    for (final e in reactionEmoji.entries) {
      if (plain(e.value) == plain(emoji)) return e.key;
    }
    return emoji;
  }

  /// the latest reaction newer than the last message, by me or on my message, still there (website rule)
  ApiMessage? _lastReaction(List<ApiMessage> msgs, ApiMessage? last) {
    ApiMessage? best;
    final after = last?.ts ?? 0;
    for (var i = msgs.length - 1; i >= 0 && i >= msgs.length - 80; i--) {
      final m = msgs[i], x = m.lr;
      if (x == null || x.at <= after || (best != null && x.at <= best.lr!.at)) continue;
      if (m.reactions[x.k]?[x.by] != true) continue;
      if (x.by != uid && m.by != uid) continue;
      best = m;
    }
    return best;
  }

  String _reactionLine(ApiMessage m, OcRoom r) {
    final x = m.lr!;
    final emoji = emojiOf(x.k);
    var text = messagePreview(m);
    if (text.length > 40) text = '${text.substring(0, 39).trim()}…';
    if (x.by == uid) return _config.t('chat.youReacted', {'emoji': emoji, 'text': text});
    return r.isPerson ? _config.t('chat.reactedDm', {'emoji': emoji, 'text': text}) : _config.t('chat.reacted', {'name': nameOf(x.by), 'emoji': emoji, 'text': text});
  }

  /// "20:14" today, "Yesterday", else "12 Dec"
  String listTime(int ms) {
    if (ms <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms), now = DateTime.now();
    final label = OcFormat.day(d, now, today: '', yesterday: _config.t('time.yesterday'));
    return label.isEmpty ? OcFormat.time(d) : label;
  }

  // ---- notifications muted per group ----
  Future<void> _loadMuted() async {
    try {
      final r = await locator<ApiService>().api.pushPrefs(const ApiPushPrefsInput());
      mutedRooms = r.muted.toSet();
      lockText = r.preview;
      _changed();
    } catch (e) {
      _log.warn('chat: muted groups not loaded', e);
    }
  }

  Future<void> setMuted(String room, bool on) async {
    final r = await locator<ApiService>().api.pushPrefs(ApiPushPrefsInput(mute: ApiPushPrefsInputMute(room: room, on: on)));
    mutedRooms = r.muted.toSet();
    _changed();
  }

  /// F4: the message text on the lock screen, or only "New message"
  Future<void> setLockText(bool on) async {
    final r = await locator<ApiService>().api.pushPrefs(ApiPushPrefsInput(preview: on));
    lockText = r.preview;
    mutedRooms = r.muted.toSet();
    _changed();
  }

  /// F3: who may start a private chat with me
  ApiMePmPolicy get pmPolicy => me?.pmPolicy ?? ApiMePmPolicy.request;

  Future<void> setPmPolicy(ApiMePmPolicy policy) async {
    final before = {'pmPolicy': pmPolicy.wire};
    _patchMe({'pmPolicy': policy.wire});
    _changed();
    await _setting('pm-policy', {'policy': policy.wire}, before, whole: true);
  }

  /// Who sees when I'm online or was last here; it works both ways. (The server leaves the hidden ones out.)
  ApiMeSeen get seenPolicy => me?.seen ?? ApiMeSeen.everyone;

  /// private chats: tell when I have read, and see when they have
  bool get readReceipts => me?.readReceipts ?? true;

  Future<void> setPrivacy({ApiMeSeen? seen, bool? receipts}) async {
    final before = {'seen': seenPolicy.wire, 'readReceipts': readReceipts};
    final now = {'seen': (seen ?? seenPolicy).wire, 'readReceipts': receipts ?? readReceipts};
    _patchMe(now);
    _changed();
    await _setting('privacy', now, before, whole: true);
  }

  /// When [person] (a private chat) was last here; null: never seen, or one of us hides it.
  int? lastSeenOf(String? person) {
    final at = rels[person]?.lastSeen;
    return at == null || at <= 0 || seenPolicy == ApiMeSeen.nobody ? null : at;
  }

  void _patchMe(Map<String, Object?> changes) {
    final h = _hello;
    if (h != null) _hello = ApiHelloEvent.fromJson({...h.toJson(), 'me': {...?h.me?.toJson(), ...changes}});
  }

  /// F2: my name and colours (or back to colours from a photo); shown at once, waits in the send queue while
  /// offline; the stream sends everyone the new profile
  Future<void> saveProfile({String? name, String? gradient, bool removePhoto = false}) async {
    final me = uid;
    final before = {'profile': me == null ? null : profiles[me]?.toJson(), 'name': locator<SessionService>().name};
    final body = {'name': ?name, 'gradient': ?gradient, if (removePhoto) 'removePhoto': true};
    _applyProfile(body);
    if (name != null) await locator<SessionService>().renamed(name);
    _changed();
    await _setting('profile', body, before);
  }

  /// My @username and about: sent at once (not queued), so a taken username is said under its field.
  Future<void> saveHandle({String? username, String? about}) async {
    final me = uid;
    if (me == null) return;
    await locator<ApiService>().api.profile(ApiProfileInput(username: username, about: about));
    final p = profiles[me];
    profiles[me] = ApiProfile.fromJson({...?p?.toJson(), 'name': p?.name ?? '', if (username != null) 'username': username.replaceFirst(RegExp(r'^@+'), '').toLowerCase(), 'about': ?about});
    _changed();
  }

  /// My profile photo (already cropped): uploaded, then shown everywhere.
  Future<void> uploadPhoto(OcUpload file) async {
    final me = uid;
    if (me == null) return;
    final r = await locator<ApiService>().api.avatar(file: file);
    final p = profiles[me];
    profiles[me] = ApiProfile.fromJson({...?p?.toJson(), 'name': p?.name ?? '', 'avatarUrl': r.avatarUrl});
    _changed();
  }

  void _applyProfile(Map<String, Object?> b) {
    final me = uid;
    if (me == null) return;
    final p = profiles[me];
    profiles[me] = ApiProfile.fromJson({...?p?.toJson(), 'name': b['name'] ?? p?.name ?? '', 'gradient': ?(b['gradient'] ?? p?.gradient), if (b['removePhoto'] == true) 'avatarUrl': null});
  }

  // ---- my settings through the send queue (chat-prefs, my-teams, chat-folders, pm-policy, privacy, profile) ----
  /// Already shown: into the send queue with its opId, then sent. [before]: the values before, to undo a refusal.
  /// [whole]: the body is the whole value (a newer one replaces older ones still waiting).
  Future<void> _setting(String call, Map<String, Object?> body, Map<String, Object?> before, {bool whole = false}) async {
    var undo = before;
    if (whole) {
      final older = await _sync.outbox.settings(call);
      if (older.isNotEmpty) undo = older.first.localJson;   // (a refusal goes back to what the server has)
      for (final q in older) {
        _pendingChanges.remove(q.clientId);
        await _sync.outbox.remove(q.clientId);
      }
    }
    final clientId = _newClientId(), opId = SyncService.newOpId();
    final payload = {'call': call, 'body': body};
    await _sync.outbox.add(opId: opId, clientId: clientId, room: '', kind: OcOutboxKind.setting, payload: payload, before: undo);
    _pendingChanges[clientId] = OcQueued(opId: opId, clientId: clientId, room: '', kind: OcOutboxKind.setting, payload: payload, localJson: undo, failed: false, attempts: 0, nextAt: 0);
    await _push(clientId);
  }

  /// show a setting still waiting (after a restart, a hello or a sync that replaced my lists)
  void _applySetting(OcQueued q) {
    final b = q.body;
    switch (q.call) {
      case 'chat-prefs':
        _applyPrefs(b);
      case 'my-teams':
        _teams = [for (final t in b['teams'] as List) t as String];
      case 'chat-folders':
        _folders = [for (final f in b['folders'] as List) ApiFolder.fromJson((f as Map).cast<String, Object?>())];
      case 'pm-policy':
        _patchMe({'pmPolicy': b['policy']});
      case 'privacy':
        _patchMe({'seen': b['seen'], 'readReceipts': b['readReceipts']});
      case 'profile':
        _applyProfile(b);
    }
  }

  void _reapplySettings() {
    for (final q in _pendingChanges.values) {
      if (q.kind == OcOutboxKind.setting) _applySetting(q);
    }
  }

  /// a refused setting: back to the values before
  void _undoSetting(OcQueued q) {
    final b = q.localJson;
    switch (q.call) {
      case 'chat-prefs':
        _pinned = [for (final x in b['pinned'] as List) x as String];
        _archived = {for (final x in b['archived'] as List) x as String};
      case 'my-teams':
        _teams = [for (final t in b['teams'] as List) t as String];
      case 'chat-folders':
        _folders = [for (final f in b['folders'] as List) ApiFolder.fromJson((f as Map).cast<String, Object?>())];
      case 'pm-policy':
        _patchMe({'pmPolicy': b['pmPolicy']});
      case 'privacy':
        _patchMe({'seen': b['seen'], 'readReceipts': b['readReceipts']});
      case 'profile':
        final me = uid, p = b['profile'];
        if (me != null) {
          if (p is Map) {
            profiles[me] = ApiProfile.fromJson(p.cast<String, Object?>());
          } else {
            profiles.remove(me);
          }
        }
        if (b['name'] case final String n when n != locator<SessionService>().name) unawaited(locator<SessionService>().renamed(n));
    }
    _reapplySettings();   // (newer ones still waiting stay shown)
  }

  /// a setting reached the server: its answer is the truth, unless a newer one of the same kind still waits
  void _settingSaved(OcQueued q, Map<String, Object?>? r) {
    if (r == null || _pendingChanges.values.any((x) => x.kind == OcOutboxKind.setting && x.call == q.call)) return;
    switch (q.call) {
      case 'chat-prefs':
        _pinned = [for (final x in r['pinned'] as List) x as String];
        _archived = {for (final x in r['archived'] as List) x as String};
      case 'my-teams':
        _teams = [for (final t in r['teams'] as List) t as String];
      case 'chat-folders':
        _folders = [for (final f in r['folders'] as List) ApiFolder.fromJson((f as Map).cast<String, Object?>())];
    }
  }

  /// leave a group or channel (also: cancel my request, decline an invitation)
  Future<void> leave(String groupId) async {
    await locator<ApiService>().api.groupLeave(ApiGroupLeaveInput(id: groupId));
    await refreshGroups();
  }

  // ---- kept on the phone ----
  Map<String, int> _readSeen() {
    try {
      final raw = _storage.read(OcStorageKeys.seen + (uid ?? 'guest'));
      if (raw == null) return {};
      return (jsonDecode(raw) as Map<String, Object?>).map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  /// the kept list belongs to "whoever is signed in" (deleted on sign-out) or to guests
  String get _keptKey => OcStorageKeys.hello + (locator<SessionService>().signedIn ? 'me' : 'guest');

  /// Keep the last `hello` for the next start. Signed in: in the phone's database (SyncService.adoptHello, with
  /// the lists `sync` changes since); guests (the website's case, not the app's): in preferences.
  Future<void> _keep(ApiHelloEvent h) async {
    if (locator<SessionService>().signedIn) return;
    try {
      await _storage.write(_keptKey, jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'hello': h.toJson()}));
    } catch (e) {
      _log.warn('chat: list not kept', e);
    }
  }

  /// Show the last list kept on the phone for whoever is signed in (until `hello` comes, or when offline).
  void _useKept() {
    if (locator<SessionService>().signedIn) {
      _keptRun = _useKeptDb();
      return;
    }
    final raw = _storage.read(_keptKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, Object?>;
      final h = ApiStreamEvent.fromJson(j['hello'] as Map<String, Object?>);
      if (h is! ApiHelloEvent) return;
      _applyHello(h, kept: true, at: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()));
    } catch (e) {
      _log.warn('chat: kept list unreadable', e);
    }
  }

  Future<void> _useKeptDb() async {
    try {
      final k = await _sync.kept(null);
      // (a copy kept in preferences by an earlier version: used once, then only the database)
      final old = _storage.read('${OcStorageKeys.hello}me');
      if (old != null) await _storage.write('${OcStorageKeys.hello}me', null);
      if (ready) return;   // (the stream answered first)
      if (k != null) {
        _applyHello(k.$1, kept: true, at: k.$2);
        await _helloRun;   // (its stored messages merged: the list is complete)
      } else if (old != null) {
        final j = jsonDecode(old) as Map<String, Object?>;
        final h = ApiStreamEvent.fromJson(j['hello'] as Map<String, Object?>);
        if (h is ApiHelloEvent) _applyHello(h, kept: true, at: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()));
      }
    } catch (e) {
      _log.warn('chat: kept list unreadable', e);
    }
  }

  // =====================================================================================================
  // Conversation (C1–C4, C10, C14)
  // =====================================================================================================

  final _states = <String, OcSendState>{};
  final _slowUntil = <String, DateTime>{};

  /// several photos sent together, until each is there: which one of how many
  final _places = <String, (int, int)>{};
  (int, int)? albumPlace(ApiMessage m) => _places[m.clientId];
  final _last = <String, (String, DateTime)>{};

  /// a message of mine on its way (pending) or that didn't go (failed); null = on the server
  OcSendState? stateOf(ApiMessage m) => m.clientId == null ? null : _states[m.clientId];

  /// a room many people read: slow mode and "repeat" apply
  bool shared(String room) => !OcRoomIds.oneToOne(room);

  int get maxLength => _config.config?.chat.maxLength ?? 400;

  /// seconds of slow mode left in [room] (members, shared rooms)
  int slowLeft(String room) {
    final until = _slowUntil[room];
    if (until == null || canEdit || !shared(room)) return 0;
    final left = until.difference(DateTime.now()).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  bool get mutedNow => uid != null && _modMuted[uid] == true;

  /// photos, videos and documents may be sent in [room]
  bool canAttach(String room) {
    if (guest || !canPost) return false;
    if (canEdit || room == OcRoomIds.support) return true;
    if (groupOf(room)?.media.view == ApiRoomMediaView.none) return false;
    if (OcRoomIds.pmUid(room) != null) return _config.config?.chat.pmPictures == true;
    return perms?.sendPictures == true;
  }

  /// polls: private chats, groups and channels where I may write; the lounge and the match rooms by the team
  bool canPoll(String room) => !guest && gate(room) == null && (OcRoomIds.pmUid(room) != null || groupOf(room) != null || (canEdit && room != OcRoomIds.support && OcRoomIds.supUid(room) == null));

  /// a contact: private chats, groups and channels where I may write
  bool canSendContact(String room) => !guest && gate(room) == null && (OcRoomIds.pmUid(room) != null || groupOf(room) != null);

  /// where I am: the same, but never where people who haven't joined can read
  bool canSendPlace(String room) => canSendContact(room) && groupOf(room)?.preview != true;

  /// The rules (API §10) for [text] in [room]: the problem as a translated text, or null.
  String? problem(String room, String text) {
    if (_unsafe.isNotEmpty && OcLinks.all(text).any((l) => isUnsafe(l.url))) return _config.t('rule.unsafeLink');
    final g = groupOf(room);
    final r = OcMessageRules.check(
      text,
      maxLength: maxLength,
      team: canEdit,
      muted: mutedNow,
      shared: shared(room),
      links: mayLink(room),
      linkRule: linkRule(room),
      slowLeft: slowLeft(room),
      bannedWords: [...?_config.config?.chat.bannedWords, ...?g?.bannedWords],
      lastText: _last[room]?.$1,
      lastAt: _last[room]?.$2,
    );
    return r == null ? null : _config.t(r.$1, r.$2);
  }

  ApiGroup? groupOf(String room) {
    final id = OcRoomIds.groupId(room);
    return id == null ? null : groups.where((g) => g.id == id).firstOrNull;
  }

  /// The body of `send` for [room] (API §4): shared rooms by id, private chats by person, the help chat by member.
  ApiSendInput _target(String room, String text, String? clientId, String? replyTo) {
    final reply = replyTo == null ? null : ApiSendInputReply(id: replyTo);
    if (room == OcRoomIds.support) return ApiSendInput(text: text, dmTo: uid, clientId: clientId, reply: reply);
    final sup = OcRoomIds.supUid(room), pm = OcRoomIds.pmUid(room);
    if (sup != null) return ApiSendInput(text: text, dmTo: sup, clientId: clientId, reply: reply);
    if (pm != null) return ApiSendInput(text: text, pmTo: pm, clientId: clientId, reply: reply);
    return ApiSendInput(text: text, room: room, clientId: clientId, reply: reply);
  }

  int _seq = 0;

  String _newClientId() => 'a${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';

  /// Send a text: it shows at once (pending) and is replaced by the server's copy (same clientId). It waits in the
  /// send queue while there is no network and goes by itself. Throws the server's refusal (the message stays,
  /// marked failed, with Retry).
  /// ([hold]: it is only kept in the send queue, its id added there; [sendHeld] sends them)
  /// ([link]: its address whose preview wasn't there yet: the send queue asks for it before the message goes)
  Future<void> send(String room, String text, {ApiMessage? replyTo, ApiMessagePreview? preview, String? link, String? opId, List<String>? hold}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final clientId = _newClientId();
    final now = DateTime.now().millisecondsSinceEpoch;
    final reply = replyTo == null ? null : quoteRef(replyTo);
    final local = ApiMessage(id: 'local-$clientId', by: uid, text: clean, ts: now, sentAt: now, room: room, reply: reply, reactions: const {}, clientId: clientId, preview: preview);
    _last[room] = (clean, DateTime.now());
    await _queue(room, OcOutboxKind.text, local, {'text': clean, 'replyTo': replyTo?.id, 'preview': ?preview?.toJson(), if (preview == null) 'link': ?link}, opId: opId, hold: hold);
  }

  /// Send a poll: a message whose text is [question] (the server's limits: `OcPoll`).
  Future<void> sendPoll(String room, String question, List<String> options, {bool multi = false, ApiMessage? replyTo}) {
    final poll = {'options': options, if (multi) 'multi': true};
    return _sendWith(room, question, {'poll': poll}, shown: {'poll': {...poll, 'votes': <String, Object?>{}}}, replyTo: replyTo);
  }

  /// Send where I am ([p]).
  Future<void> sendPlace(String room, OcPlace p, {ApiMessage? replyTo}) => _sendWith(room, p.text, {'loc': p.toJson()}, replyTo: replyTo);

  /// Send a GIF ([fwd]: sent on from another chat).
  Future<void> sendGif(String room, OcGif gif, {ApiMessage? replyTo, bool fwd = false}) => _sendWith(room, OcGif.text, {'gif': gif.toJson(), if (fwd) 'fwd': true}, replyTo: replyTo);

  /// Send someone on TalkBie: one of my contacts, or myself.
  Future<void> sendContact(String room, String person, {ApiMessage? replyTo}) {
    final p = profiles[person], handle = p?.username ?? '';
    return _sendWith(room, '${p?.name ?? nameOf(person)}${handle.isEmpty ? '' : ' (@$handle)'}', {'contact': {'uid': person}}, replyTo: replyTo);
  }

  /// A message that is more than its [text] (what older apps show): [extra] goes to the server, [shown] is how my own copy has it.
  Future<void> _sendWith(String room, String text, Map<String, Object?> extra, {Map<String, Object?>? shown, ApiMessage? replyTo}) async {
    final clientId = _newClientId(), now = DateTime.now().millisecondsSinceEpoch;
    final plain = ApiMessage(id: 'local-$clientId', by: uid, text: text, ts: now, sentAt: now, room: room, reply: replyTo == null ? null : quoteRef(replyTo), reactions: const {}, clientId: clientId);
    await _queue(room, OcOutboxKind.text, ApiMessage.fromJson({...plain.toJson(), ...shown ?? extra}), {'text': text, 'replyTo': replyTo?.id, ...extra});
  }

  /// a poll, a place, a person or an invitation: it isn't edited, forwarded or saved
  static bool isCard(ApiMessage m) => m.poll != null || m.loc != null || m.contact != null || m.invite != null;

  /// My vote in the poll [id]: the answers [choice], all of them (none: taken back). Shown at once; it waits in the send queue
  /// while offline.
  Future<void> vote(String id, Set<int> choice) async {
    final m = _find(id), me = uid;   // (as the server has it: in a sealed poll the votes are sealed)
    if (m?.poll == null || me == null) return;
    final text = OcPoll.text(choice), sealed = m!.cipher == null || choice.isEmpty ? null : _e2ee.sealVote(m, text);
    if (m.cipher != null && choice.isNotEmpty && sealed == null) throw OcError(status: 403, message: _config.t('poll.err.wait'));
    _voted(m, choice.isEmpty ? null : sealed ?? text);
    await _change(OcOutboxKind.vote, m, {'id': id, if (sealed != null) 'sealed': sealed else 'choice': choice.toList()..sort()});
  }

  /// [vote] is mine now in [m] (null: none); the others' stay as they are
  void _voted(ApiMessage m, String? vote, {bool notify = true}) {
    final poll = _find(m.id)?.poll, me = uid;
    if (poll == null || me == null) return;
    _replace(m, {'poll': {...poll.toJson(), 'votes': {...poll.votes}..remove(me)..addAll({me: ?vote})}}, notify: notify);
  }

  /// A reply written in a notification (NoticeService). [key] names this reply: the phone may hand it over twice (the app
  /// was closed in between), it is sent once. In the lounge and the match rooms it quotes the message it answers.
  Future<void> sendFromNotice(String room, String text, {required String key, String? messageId}) async {
    for (final q in await _sync.outbox.all()) {
      if (q.opId == key) return _push(q.clientId);
    }
    final busy = shared(room) && OcRoomIds.groupId(room) == null;
    final quote = busy ? messages(room).where((m) => m.id == messageId).firstOrNull : null;
    await send(room, text, replyTo: quote, opId: key.isEmpty ? null : key);
  }

  /// this change waits in the send queue
  Future<bool> isQueued(String opId) async => (await _sync.outbox.all()).any((q) => q.opId == opId && !q.failed);

  /// Show [local] at once, put it in the send queue (one write: it survives a restart), then send it.
  Future<void> _queue(String room, OcOutboxKind kind, ApiMessage local, Map<String, Object?> payload, {OcUpload? file, String? opId, List<String>? hold}) async {
    final clientId = local.clientId!;
    final list = _msgs[room] ??= [], at = list.indexWhere((x) => x.clientId == clientId);
    if (kind == OcOutboxKind.photo && local.image?.thumb != null) {
      _mineAs[clientId] = local.image!.thumb!;
      if (_mineAs.length > 12) _mineAs.remove(_mineAs.keys.first);
    }
    // (a video is there since it was picked)
    at < 0 ? list.add(local) : list[at] = local;
    _states[clientId] = OcSendState.pending;
    _changed();
    final t = _target(room, '', clientId, null);
    try {
      await _sync.outbox.add(
        opId: opId ?? SyncService.newOpId(),
        clientId: clientId,
        room: room,
        kind: kind,
        payload: {
          ...payload,
          'room': t.room,
          'pmTo': t.pmTo,
          'dmTo': t.dmTo,
          if (file != null) 'filename': file.filename,
          if (file != null) 'contentType': file.contentType,
        }..removeWhere((_, v) => v == null),
        file: file == null ? null : Uint8List.fromList(file.bytes),
        local: local,
      );
    } catch (e, s) {
      _log.error('chat: message not queued', e, s);
      _states[clientId] = OcSendState.failed;
      _changed();
      rethrow;
    }
    await markSeen(room);
    if (hold != null) {
      hold.add(clientId);
      return;
    }
    await _push(clientId);
  }

  /// Several messages at once (an album, one thing shared to several chats): each was shown and kept in the queue first
  /// (`hold`), so closing the app during the uploads loses none; now they go. False: some still wait for the network. The
  /// first refusal is thrown once all were tried (each refused one keeps its Retry).
  Future<bool> sendHeld(List<String> held) async {
    OcError? first;
    var all = true;
    for (final id in held) {
      final e = await _sync.deliver(id);
      if (e is OcRefused) first ??= e.error;
      if (e is! OcSent && e is! OcDropped) all = false;
    }
    if (first != null) throw first;
    return all;
  }

  /// send a queued message now; the server's refusal is thrown (no network: it waits, nothing thrown)
  Future<void> _push(String clientId) async {
    final e = await _sync.deliver(clientId);
    if (e is OcRefused) throw e.error;
  }

  /// a queued message reached the server: the local copy takes its id until the stream's copy replaces it
  /// ([preview]: the one of its link, found while it waited)
  void _sent(String clientId, String room, String id, {Object? preview}) {
    _states.remove(clientId);
    _places.remove(clientId);
    final list = _msgs[room];
    final i = list?.indexWhere((x) => x.clientId == clientId && x.id.startsWith('local-')) ?? -1;
    if (i >= 0) {
      final sent = ApiMessage.fromJson({...list![i].toJson(), 'preview': ?preview, 'id': id, 'room': OcRoomIds.stored(room, uid: uid)});
      list[i] = sent;
      // kept on the phone as the server has it, so reading the room back finds it (the server's own copy, with its
      // stamp and the address of its file, replaces it when it comes, or is here already)
      if (_keeps) unawaited(_store([sent], onlyNew: true));
    }
    if (shared(room) && !canEdit) {
      final s = _config.config?.chat.slowSeconds ?? 0;
      if (s > 0) _slowUntil[room] = DateTime.now().add(Duration(seconds: s));
    }
  }

  /// C6 a photo (with an optional caption): shown at once from the phone's copy, then uploaded
  Future<void> sendPhoto(String room, OcPickedPhoto photo, {String caption = '', ApiMessage? replyTo, String? batch, bool once = false}) =>
      _sendMedia(room, caption.trim(), replyTo, photo: photo, batch: batch, once: once);

  /// several photos sent together (an album: the server lets them through slow mode as one post); the caption goes
  /// with the first
  Future<void> sendAlbum(String room, List<OcPickedPhoto> photos, {String caption = '', List<String>? hold}) async {
    final batch = 'b${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    final held = hold ?? <String>[];
    for (var i = 0; i < photos.length; i++) {
      await _sendMedia(room, i == 0 ? caption.trim() : '', null, photo: photos[i], batch: photos.length > 1 ? batch : null, place: photos.length > 1 ? (i + 1, photos.length) : null, hold: held);
    }
    if (hold == null) await sendHeld(held);
  }

  /// C8 a sticker on its own (its address as `config.stickers` / `stickers` give it); kept in my recent ones
  Future<void> sendSticker(String room, String url, {ApiMessage? replyTo}) async {
    await _rememberSticker(url);
    await _sendMedia(room, '', replyTo, sticker: url);
  }

  // ---- C8 recent stickers (this phone) ----
  List<String>? _recent;
  List<String> get recentStickers => _recent ??= [for (final x in (jsonDecode(_storage.read(OcStorageKeys.recentStickers) ?? '[]') as List)) x as String];

  Future<void> _rememberSticker(String url) async {
    _recent = [url, ...recentStickers.where((x) => x != url)].take(16).toList();
    await _storage.write(OcStorageKeys.recentStickers, jsonEncode(_recent));
  }

  /// a video (squeezed and with its first frame already) and a document
  Future<void> sendVideo(String room, OcPickedVideo video, {String caption = '', ApiMessage? replyTo, List<String>? hold}) => _sendMedia(room, caption.trim(), replyTo, video: video, hold: hold);
  Future<void> sendDocument(String room, OcPickedDoc doc, {String caption = '', ApiMessage? replyTo, List<String>? hold}) => _sendMedia(room, caption.trim(), replyTo, doc: doc, hold: hold);

  /// C5 a voice message
  Future<void> sendVoice(String room, OcRecording voice, {ApiMessage? replyTo}) => _sendMedia(room, '', replyTo, voice: voice);

  Future<void> _sendMedia(String room, String text, ApiMessage? replyTo, {OcPickedPhoto? photo, OcRecording? voice, OcPickedVideo? video, OcPickedDoc? doc, String? batch, (int, int)? place, String? sticker, ApiMessagePreview? preview, bool fwd = false, bool once = false, List<String>? hold, ApiMessage? shown}) async {
    final clientId = shown?.clientId ?? _newClientId();
    final reply = replyTo == null ? null : quoteRef(replyTo);
    final now = shown?.ts ?? DateTime.now().millisecondsSinceEpoch;
    final local = ApiMessage(
      id: 'local-$clientId',
      by: uid,
      text: once ? '' : text,
      ts: now,
      sentAt: now,
      room: room,
      reply: reply,
      reactions: const {},
      clientId: clientId,
      // (a view-once photo: I can't look at it again either)
      once: once ? const ApiMessageOnce(by: []) : null,
      // (the phone's copy as the preview: no address yet)
      image: photo == null || once ? null : ApiChatImage(url: '', w: photo.width, h: photo.height, thumb: 'data:${photo.upload.contentType ?? 'image/jpeg'};base64,${base64Encode(photo.upload.bytes)}'),
      voice: voice == null ? null : ApiVoiceInfo(url: '', dur: voice.seconds, peaks: voice.peaks),
      video: video == null
          ? null
          : ApiMessageVideo(url: '', dur: video.seconds, w: video.width, h: video.height, thumb: video.thumb.bytes.isEmpty ? null : 'data:image/jpeg;base64,${base64Encode(video.thumb.bytes)}', size: video.upload.bytes.length),
      doc: doc == null ? null : ApiMessageDoc(url: '', name: doc.name, mime: doc.mime, size: doc.upload.bytes.length),
      sticker: sticker,
      preview: preview,
      fwd: fwd ? true : null,
    );
    final kind = photo != null ? OcOutboxKind.photo : voice != null ? OcOutboxKind.voice : video != null ? OcOutboxKind.video : doc != null ? OcOutboxKind.doc : sticker != null ? OcOutboxKind.sticker : OcOutboxKind.text;
    if (place != null) _places[clientId] = place;
    await _queue(room, kind, local, {
      'text': text,
      'replyTo': replyTo?.id,
      'batch': batch,
      if (place != null) 'place': [place.$1, place.$2],
      'sticker': sticker,
      'preview': ?preview?.toJson(),
      if (fwd) 'fwd': true,
      if (once) 'once': true,
      if (voice != null) 'seconds': voice.seconds,
      if (voice != null) 'peaks': voice.peaks,
      if (video != null) 'seconds': video.seconds,
      if (video != null) 'w': video.width,
      if (video != null) 'h': video.height,
      if (video != null) 'thumbB64': base64Encode(video.thumb.bytes),
      if (doc != null) 'name': doc.name,
      if (doc != null) 'mime': doc.mime,
    }, file: photo?.upload ?? voice?.upload ?? video?.upload ?? doc?.upload, hold: hold);
  }

  /// try a refused message again
  Future<void> retry(ApiMessage m) async {
    final id = m.clientId;
    if (id == null || _states[id] != OcSendState.failed) return;
    _states[id] = OcSendState.pending;
    _why.remove(id);
    _changed();
    await _sync.outbox.again(id);
    await _push(id);
  }

  /// what the server said about a message it refused (null: nothing, or it was the network)
  String? whyNot(ApiMessage m) => m.clientId == null ? null : _why[m.clientId];
  final _why = <String, String>{};
  void _say(String clientId, String? why) => why == null || why.isEmpty ? _why.remove(clientId) : _why[clientId] = why;

  // ---- my own photos and files: kept as I sent them, so that sending one doesn't make me load it again ----
  /// the photo as my phone had it, by `clientId` (the server's copy has it too): shown until that copy is there (the last ones, in
  /// memory)
  final _mineAs = <String, String>{};
  String? ownPhoto(ApiMessage m) => m.clientId == null || m.once != null ? null : _mineAs[m.clientId];

  void _keepMine(OcSent e) {
    final q = e.item, file = q?.file;
    if (q == null || file == null) return;
    // (an encrypted one is kept by E2eeService; nothing keeps a view-once photo)
    if (q.payload['sealed'] != null || q.payload['once'] == true) return;
    final kind = switch (q.kind) { OcOutboxKind.photo => OcFileKind.photo, OcOutboxKind.video => OcFileKind.video, OcOutboxKind.voice => OcFileKind.voice, OcOutboxKind.doc => OcFileKind.doc, _ => null };
    if (kind != null) locator<MessageFilesService>().keepMine(e.id, MessageFilesService.mineName(kind, q.payload['name'] as String?), file);
  }

  /// Send the video at [path], or the part [cut] of it ([look]: what that looks like): it is in the chat at once, is made smaller there, then goes like any
  /// other. Throws [OcMediaLimit] when it can't be sent.
  Future<void> sendVideoFrom(String room, String path, OcVideoLook look, {OcVideoCut? cut, String caption = '', ApiMessage? replyTo}) async {
    final clientId = _newClientId(), now = DateTime.now().millisecondsSinceEpoch, transfers = locator<TransferService>();
    final shown = ApiMessage(
      id: 'local-$clientId',
      by: uid,
      text: caption.trim(),
      ts: now,
      sentAt: now,
      room: room,
      reply: replyTo == null ? null : quoteRef(replyTo),
      reactions: const {},
      clientId: clientId,
      video: ApiMessageVideo(url: '', dur: look.seconds, w: look.width, h: look.height, thumb: look.thumb.isEmpty ? null : 'data:image/jpeg;base64,${base64Encode(look.thumb)}'),
    );
    final watch = transfers.begin(clientId);
    (_msgs[room] ??= []).add(shown);
    _states[clientId] = OcSendState.pending;
    _changed();
    final OcPickedVideo video;
    try {
      video = await locator<MediaService>().videoFrom(path, cut: cut, watch: watch, onPart: (p) => transfers.prepare(clientId, p));
      if (watch.isStopped || !_states.containsKey(clientId)) return discard(shown);
    } on OcStopped {
      return discard(shown);
    } catch (_) {
      discard(shown);
      rethrow;
    } finally {
      transfers.end(clientId, watch);
    }
    await _sendMedia(room, caption.trim(), replyTo, video: video, shown: shown);
  }

  /// forget a message that didn't go (out of the send queue too); one on its way is stopped
  void discard(ApiMessage m) {
    final id = m.clientId;
    if (id == null) return;
    _states.remove(id);
    _places.remove(id);
    _why.remove(id);
    unawaited(_sync.drop(id).catchError((Object e) {
      _log.warn('chat: queued message not removed', e);
    }));
    for (final list in _msgs.values) {
      list.removeWhere((x) => x.clientId == id && x.id.startsWith('local-'));
    }
    _changed();
  }

  /// React (one per person; the same again removes it). Shown at once; it waits in the send queue while offline;
  /// the server's copy follows. A refusal undoes it and is thrown.
  Future<void> react(ApiMessage m, String key) async {
    if (uid == null) return;
    final on = m.reactions[key]?[uid] != true;
    _replace(m, {'reactions': _reacted(m, key, on)});
    await _change(OcOutboxKind.react, m, {'id': m.id, 'key': key, 'on': on});
  }

  /// [m]'s reactions after mine on [key] is set ([on]) or taken back (one per person)
  Map<String, Map<String, bool>> _reacted(ApiMessage m, String key, bool on) {
    final me = uid;
    final next = <String, Map<String, bool>>{};
    m.reactions.forEach((k, who) {
      final keep = Map.of(who)..remove(me);
      if (keep.isNotEmpty) next[k] = keep;
    });
    if (on && me != null) (next[key] ??= {})[me] = true;
    return next;
  }

  /// A change to a message already sent (react, edit, remove), already shown: into the send queue with its opId,
  /// then sent. [before]: the message as it was, to undo a refusal. Offline: it waits (and is shown again after a
  /// restart).
  Future<void> _change(OcOutboxKind kind, ApiMessage before, Map<String, Object?> payload) async {
    if (before.id.startsWith('local-')) return;   // (not on the server yet)
    final clientId = _newClientId(), opId = SyncService.newOpId(), room = OcRoomIds.app(before.room, uid: uid, staff: staff) ?? before.room;
    await _sync.outbox.add(opId: opId, clientId: clientId, room: room, kind: kind, payload: payload, local: before);
    _pendingChanges[clientId] = OcQueued(opId: opId, clientId: clientId, room: room, kind: kind, payload: payload, localJson: before.toJson(), failed: false, attempts: 0, nextAt: 0);
    await _push(clientId);
  }

  /// show a queued change again (after a restart or a new hello)
  void _applyChange(OcQueued q, {bool notify = true}) {
    final id = q.payload['id'] as String?;
    final m = id == null ? null : _find(id);
    if (m == null) return;
    switch (q.kind) {
      case OcOutboxKind.react:
        _replace(m, {'reactions': _reacted(m, q.payload['key'] as String, q.payload['on'] == true)}, notify: notify);
      case OcOutboxKind.edit:
        _replace(m, {'text': q.payload['text'], 'edited': q.payload['at']}, notify: notify);
      case OcOutboxKind.pin:
        _showPinned(m, q.payload['on'] == true ? (q.payload['at'] as num?)?.toInt() : null, notify: notify);
      case OcOutboxKind.vote:
        final choice = (q.payload['choice'] as List?)?.cast<int>() ?? const <int>[];
        _voted(m, q.payload['sealed'] as String? ?? (choice.isEmpty ? null : OcPoll.text(choice)), notify: notify);
      default:
        break;
    }
  }

  /// a refused change: back as it was
  void _undo(OcQueued q) {
    switch (q.kind) {
      case OcOutboxKind.react:
        _replace(q.local, {'reactions': q.local.reactions});
      case OcOutboxKind.edit:
        _replace(q.local, {'text': q.local.text, 'edited': q.local.edited});
      case OcOutboxKind.pin:
        _showPinned(q.local, q.local.pin);
      case OcOutboxKind.vote:
        _voted(q.local, q.local.poll?.votes[uid]);
      default:
        break;
    }
  }

  ApiMessage? _find(String id) {
    for (final list in _msgs.values) {
      for (final m in list) {
        if (m.id == id) return m;
      }
    }
    return null;
  }

  void _replace(ApiMessage m, Map<String, Object?> changes, {bool notify = true}) {
    for (final list in _msgs.values) {
      final i = list.indexWhere((x) => x.id == m.id);
      if (i >= 0) {
        list[i] = ApiMessage.fromJson({...list[i].toJson(), ...changes});
        if (notify) _changed();
        return;
      }
    }
  }

  /// Delete for everyone (my message, or the team: anyone's). Everyone sees it, so it waits for the server's
  /// answer: gone once the server confirms; no network or a refusal is thrown and the message stays. (Not queued.)
  Future<void> remove(ApiMessage m) async {
    await locator<ApiService>().api.remove(ApiRemoveInput(id: m.id, opId: SyncService.newOpId()));
    if (_keeps) {
      try {
        await _sync.messages.remove([m.id]);
      } catch (e) {
        _log.warn('chat: deleted message still kept', e);
      }
    }
    _drop(m.id);
  }

  /// Delete for me: gone from this phone at once, and never shown again here; the server and the others keep it.
  Future<void> hideForMe(ApiMessage m) {
    _mine.note('del', m.id, m.room);
    return _hideForMe(m.id, m.room);
  }

  Future<void> _hideForMe(String id, String serverRoom) async {
    if (_keeps) await _sync.hidden.hide(id, serverRoom);
    _deletedForMe = {..._deletedForMe, id};
    _drop(id);
  }

  /// I did this on another device of mine (DevicesService): the same here, without telling it back.
  Future<void> applyMine(String kind, String id, Object? value) async {
    switch (kind) {
      case 'seen' when value is num:
        final at = value.toInt();
        if ((_seen[id] ?? 0) >= at) return;
        _seen[id] = at;
        _changed();
        unawaited(locator<NoticeService>().clear(id));   // (read there: its notification goes here too)
        await _storage.write(OcStorageKeys.seen + (uid ?? 'guest'), jsonEncode(_seen));
      case 'unread':
        await _marks.setUnread(id, value == true);
      case 'clear' when value is num:
        await _clearTo(id, value.toInt());
      case 'del' when value is String:
        await _hideForMe(id, value);
      case 'saved':
        await _saved.set(id, value is Map ? OcSaved.fromJson(value.cast<String, Object?>()) : null);
      case 'by' when id.contains('|'):
        final at = id.lastIndexOf('|');
        await _hideAuthor(id.substring(0, at), id.substring(at + 1), value == true);
      case 'shield':
        await _setShield(id, value == true);
    }
  }

  void _drop(String id) {
    _pins.updateAll((_, list) => [for (final m in list) if (m.id != id) m]);
    for (final list in _msgs.values) {
      list.removeWhere((x) => x.id == id);
    }
    _changed();
  }

  /// how long after sending my message can still be changed (the server's limit)
  static const editWindow = Duration(hours: 1);

  /// my own message, sent, not a forwarded copy or a match event, with text (or a photo caption), within an hour
  bool canChange(ApiMessage m) =>
      m.by != null && m.by == uid && !m.id.startsWith('local-') && m.fwd != true && !ocIsLine(m) && m.once == null && !isCard(m) && m.gif == null && m.voice == null && m.locked == null &&
      (m.text.isNotEmpty || m.image != null) && DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(m.ts)) < editWindow;

  /// change my message's text; shown at once (everyone else gets it with the `msg` event); it waits in the send
  /// queue while offline
  Future<void> edit(ApiMessage m, String text) async {
    if (text == m.text) return;
    final at = DateTime.now().millisecondsSinceEpoch;
    _replace(m, {'text': text, 'edited': at});
    // a sealed message is edited by sealing the new text for the same chat (E2eeService.sealEdit)
    final sealedTo = m.cipher == null ? null : OcRoomIds.app(m.room, uid: uid, staff: staff) ?? m.room;
    await _change(OcOutboxKind.edit, m, {'id': m.id, 'text': text, 'at': at, 'sealedTo': ?sealedTo});
  }

  /// J4: report with why (and a line for the team); the author never learns who
  Future<void> report(ApiMessage m, {ApiReportInputReason? reason, String? note}) async {
    // a sealed message: the team gets its text as this phone shows it (marked as the reporter's copy)
    final plain = m.cipher == null ? null : _e2ee.show(m).text;
    await locator<ApiService>().api.report(ApiReportInput(id: m.id, reason: reason, note: note == null || note.trim().isEmpty ? null : note.trim(), plain: plain));
    myReports = {...myReports, m.id};
    _changed();
  }

  /// copy a message to up to 5 chats; the result says which failed and why
  Future<ApiForwardResult> forward(ApiMessage m, List<String> to) async {
    // (the server copies text, pictures and voice only: a video or a document is sent on by this phone, from its own copy)
    if (m.cipher == null && m.video == null && m.doc == null) return locator<ApiService>().api.forward(ApiForwardInput(id: m.id, to: to));
    return _forwardSealed(m.cipher == null ? m : _e2ee.show(m), to);
  }

  /// Several messages of one chat to up to 5 chats, in their order. Those the server can copy go in one call (they
  /// count as one for slow mode); the others are sent on by this phone.
  Future<ApiForwardResult> forwardAll(List<ApiMessage> list, List<String> to) async {
    if (list.length == 1) return forward(list.single, to);
    bool byServer(ApiMessage m) => m.cipher == null && m.video == null && m.doc == null;
    var sent = 0;
    final failed = <ApiForwardResultFailedItem>[];
    for (var i = 0; i < list.length;) {
      var end = i + 1;
      while (byServer(list[i]) && end < list.length && byServer(list[end])) {
        end++;
      }
      try {
        final part = list.sublist(i, end);
        final r = part.length > 1 ? await locator<ApiService>().api.forward(ApiForwardInput(ids: [for (final m in part) m.id], to: to)) : await forward(part.single, to);
        sent += r.sent;
        failed.addAll(r.failed);
      } on OcError catch (e) {
        if (e.offline) rethrow;
        failed.add(ApiForwardResultFailedItem(to: '', error: e.message ?? _config.t('auth.err.generic')));   // (the others still go)
      }
      i = end;
    }
    return ApiForwardResult(sent: sent, failed: failed);
  }

  /// the bytes of the file of [m]: from the phone, downloaded (and checked) first when it isn't here
  Future<Uint8List> _bytesOf(ApiMessage m) async {
    try {
      final at = await locator<MessageFilesService>().bring(m);
      if (at != null) return await File.fromUri(Uri.parse(at)).readAsBytes();
    } catch (e) {
      _log.warn('chat: the file of ${m.id} is not here', e);
    }
    throw OcError(status: 403, message: _config.t('fwd.err.media'));
  }

  /// A9: the server can't copy a sealed message (it can't read it): this phone sends what it shows again to each
  /// chat, through the send queue (sealed again where the chat is sealed, its attachment encrypted again), marked
  /// forwarded. The same rules as the server's (who may forward is checked by the menu).
  Future<ApiForwardResult> _forwardSealed(ApiMessage m, List<String> to) async {
    if (isCard(m)) throw OcError(status: 403, message: _config.t('fwd.err.notAllowed'));
    if (m.locked != null || m.expired != null || m.once != null) throw OcError(status: 403, message: _config.t('fwd.err.media'));
    if ((m.image != null || m.voice != null || m.video != null || m.doc != null) && m.nosave == true && !canEdit) throw OcError(status: 403, message: _config.t('fwd.err.noSave'));
    OcPickedPhoto? photo;
    OcRecording? voice;
    OcPickedVideo? video;
    OcPickedDoc? doc;
    final vid = m.video, document = m.doc;
    if (vid != null || document != null) {
      final bytes = await _bytesOf(m);
      if (vid != null) {
        final t = vid.thumb, i = t?.indexOf('base64,') ?? -1;
        video = OcPickedVideo(
          upload: OcUpload(bytes: bytes, filename: 'video.mp4', contentType: 'video/mp4'),
          thumb: OcUpload(bytes: t == null || i < 0 ? const <int>[] : base64Decode(t.substring(i + 7)), filename: 'thumb.jpg', contentType: 'image/jpeg'),
          width: vid.w,
          height: vid.h,
          seconds: vid.dur,
        );
      }
      if (document != null) doc = OcPickedDoc(upload: OcUpload(bytes: bytes, filename: document.name, contentType: document.mime), name: document.name, mime: document.mime);
    }
    final img = m.image, v = m.voice;
    if (img != null || v != null) {
      final bytes = await _bytesOf(m);
      if (img != null) photo = OcPickedPhoto(upload: OcUpload(bytes: bytes, filename: 'photo.jpg', contentType: 'image/jpeg'), width: img.w, height: img.h);
      if (v != null) voice = OcRecording(upload: OcUpload(bytes: bytes, filename: 'voice.m4a', contentType: 'audio/mp4'), seconds: v.dur.toDouble(), peaks: v.peaks);
    }
    if (m.text.isEmpty && photo == null && voice == null && video == null && doc == null && m.sticker == null) throw OcError(status: 404, message: _config.t('chat.quoteGone'));
    var sent = 0;
    final failed = <ApiForwardResultFailedItem>[];
    for (final room in to) {
      // (the server can't read a sealed copy: a link stays out of the groups here)
      if (!mayLink(room) && OcLinks.has(m.text)) {
        failed.add(ApiForwardResultFailedItem(to: room, error: _config.t(linkRule(room))));
        continue;
      }
      try {
        if (OcGif.of(m) case final gif?) {
          if (!canAttach(room)) throw OcError(status: 403, message: _config.t('chat.err.mediaOff'));
          await sendGif(room, gif, fwd: true);
          sent++;
          continue;
        }
        await _sendMedia(room, m.text, null, photo: photo, voice: voice, video: video, doc: doc, sticker: m.sticker, preview: m.preview, fwd: true);
        sent++;
      } on OcError catch (e) {
        failed.add(ApiForwardResultFailedItem(to: room, error: e.message ?? _config.t('auth.err.generic')));
      } catch (e) {
        _log.warn('chat: sealed message not forwarded to $room', e);
        failed.add(ApiForwardResultFailedItem(to: room, error: _config.t('auth.err.generic')));
      }
    }
    return ApiForwardResult(sent: sent, failed: failed);
  }

  /// Messages holding [q] (2 letters or more), searched on the phone (its database, and what is only in memory: mine
  /// on their way), newest first. [room]: in that chat only. Sealed ones are found by the text opened here.
  Future<List<({String room, ApiMessage m})>> searchMessages(String q, {String? room, int limit = 200}) async {
    final needle = q.trim().toLowerCase();
    if (needle.length < 2) return const [];
    final out = <({String room, ApiMessage m})>[];
    final seen = <String>{};
    void add(String appRoom, ApiMessage raw) {
      if (room != null && appRoom != room) return;
      if (ocIsLine(raw) || raw.once != null || raw.deleted == true || ocExpired(raw) || _deletedForMe.contains(raw.id) || !seen.add(raw.id)) return;
      if (unopened(raw) != null) return;   // (nothing of it is known here)
      final m = _e2ee.show(raw);
      if (!m.text.toLowerCase().contains(needle) || hidden(appRoom, m) || hidesAuthor(appRoom, m.by)) return;
      out.add((room: appRoom, m: m));
    }

    // what is on screen now first (it may be newer than the stored copy)
    for (final e in _msgs.entries) {
      for (final m in e.value) {
        add(e.key, m);
      }
    }
    if (_keeps) {
      try {
        for (final m in await _sync.messages.search(needle, limit: limit)) {
          final r = OcRoomIds.app(m.room, uid: uid, staff: staff);
          if (r != null) add(r, m);
        }
      } catch (e) {
        _log.warn('chat: phone search failed', e);
      }
    }
    out.sort((a, b) => b.m.ts.compareTo(a.m.ts));
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  /// Bring the messages of [room] back to [ts] into the conversation (from the phone first; the server only for
  /// what is not stored): so a search result far back can be shown in place.
  Future<void> reach(String room, int ts) async {
    for (var i = 0; i < 60; i++) {
      final kept = messages(room).where((m) => !m.id.startsWith('local-'));
      if (kept.isEmpty || _oldest(kept) <= ts || !hasOlder(room)) return;
      if (!await loadOlder(room)) return;
    }
  }

  /// [reach], and a page above it from the phone (to read the message in its place; never the server for that)
  Future<void> reachWithContext(String room, int ts) async {
    await reach(room, ts);
    final kept = messages(room).where((m) => !m.id.startsWith('local-'));
    if (kept.isNotEmpty && _oldest(kept) >= ts) await loadOlder(room, phoneOnly: true);
  }

  /// older messages exist (until `history` says there are none)
  bool hasOlder(String room) => !_complete.contains(room) && _held(room).where((m) => !m.id.startsWith('local-')).isNotEmpty;

  /// load 40 older messages; false = none left. [phoneOnly]: only what is stored on the phone (no server)
  Future<bool> loadOlder(String room, {bool phoneOnly = false}) async {
    final since = _since(room);
    while (true) {
      final before = messages(room).length, got = await _olderPage(room, phoneOnly: phoneOnly);
      // from before I joined an encrypted group nothing shows, unless I was in it then and this phone still has it: the
      // phone is read to its end, and one page of the server with nothing to show ends it
      if (since == 0 || !got.more || messages(room).length > before || _oldest(_held(room)) >= since) return got.more;
      if (got.asked) {
        _complete.add(room);
        _changed();
        return false;
      }
    }
  }

  /// one page; [asked]: it came from the server
  Future<({bool more, bool asked})> _olderPage(String room, {required bool phoneOnly}) async {
    final list = _held(room).where((m) => !m.id.startsWith('local-')).toList();
    if (list.isEmpty || _complete.contains(room)) return (more: false, asked: false);
    final oldest = _oldest(list);
    // the phone's own database first: older messages kept there show at once, with no wait for the server
    if (_keeps) {
      try {
        final stored = await _sync.messages.older(list.first.room, oldest);
        if (stored.isNotEmpty) {
          final have = {for (final m in _held(room)) m.id};
          final fresh = stored.where((m) => !have.contains(m.id)).toList();
          if (fresh.isNotEmpty) {
            _msgs[room] = _inOrder([...fresh, ..._held(room)]);
            _changed();
            return (more: true, asked: false);
          }
        }
      } catch (e) {
        _log.warn('chat: older messages not read from the phone', e);
      }
    }
    if (phoneOnly) return (more: false, asked: false);
    final ApiHistoryResult r;
    try {
      r = await locator<ApiService>().api.history(ApiHistoryInput(room: room, before: oldest));
    } on OcError catch (e) {
      // offline: the older messages kept on the phone, if any
      if (!e.offline) rethrow;
      final kept = await _sync.messages.older(list.first.room, oldest);
      if (kept.isEmpty) rethrow;
      final have = {for (final m in _held(room)) m.id};
      _msgs[room] = _inOrder([...kept.where((m) => !have.contains(m.id)), ..._held(room)]);
      _changed();
      return (more: true, asked: false);
    }
    _mergeProfiles(r.profiles);
    var got = r.list;
    if (_keeps) {
      // kept first, then shown from the phone (what shows is what is kept)
      try {
        await _store(r.list);
        got = await _sync.messages.older(list.first.room, oldest, limit: r.list.length);
      } catch (e) {
        _log.warn('chat: older messages not kept', e);
      }
    }
    final have = {for (final m in _held(room)) m.id};
    final older = got.where((m) => !have.contains(m.id) && !_deletedForMe.contains(m.id)).toList();
    _msgs[room] = _inOrder([...older, ..._held(room)]);
    if (!r.more || older.isEmpty) _complete.add(room);
    _changed();
    return (more: r.more, asked: true);
  }

  // ---- receipts: delivered when a message reaches the phone, read when the chat is on screen ----
  final _receiptQueue = <String, ApiReceiptInputItemsItem>{};
  Timer? _receiptTimer;

  bool _wantsReceipts(String room) {
    if (guest) return false;
    if (OcRoomIds.oneToOne(room)) return true;
    final g = groupOf(room);
    return g != null && g.status == ApiGroupStatus.member;
  }

  void _delivered(ApiMessage m) {
    final room = OcRoomIds.app(m.room, uid: uid, staff: staff);
    if (room == null || m.by == uid || m.ev != null || !_wantsReceipts(room)) return;
    _queueReceipt(room, ApiReceiptInputItemsItemKind.delivered, m.ts);
  }

  /// the conversation is on screen: seen (unread), and a read receipt to the other side
  Future<void> markRead(String room) async {
    unawaited(locator<NoticeService>().clear(room));   // (its notification goes)
    await markSeen(room);
    if (!_wantsReceipts(room)) return;
    final theirs = messages(room).where((m) => m.by != uid && m.ev == null && !m.id.startsWith('local-'));
    if (theirs.isEmpty) return;
    // (read receipts off: the phone does not even say it; the server also keeps to the other side's choice)
    final tell = readReceipts || OcRoomIds.pmUid(room) == null;
    _queueReceipt(room, tell ? ApiReceiptInputItemsItemKind.read : ApiReceiptInputItemsItemKind.delivered, theirs.last.ts);
  }

  void _queueReceipt(String room, ApiReceiptInputItemsItemKind kind, int ts) {
    final key = '$room|${kind.wire}';
    final had = _receiptQueue[key];
    if (had != null && had.ts >= ts) return;
    _receiptQueue[key] = ApiReceiptInputItemsItem(room: room, kind: kind, ts: ts);
    _receiptTimer ??= Timer(const Duration(milliseconds: 800), _sendReceipts);
  }

  Future<void> _sendReceipts() async {
    _receiptTimer = null;
    final items = _receiptQueue.values.take(50).toList();
    _receiptQueue.clear();
    if (items.isEmpty || fromKept) return;
    try {
      await locator<ApiService>().api.receipt(ApiReceiptInput(items: items));
    } catch (e) {
      _log.warn('chat: receipts not sent', e);
    }
  }

  /// who has read / received my message (C14): reader → their receipt
  Map<String, ApiReceipt> receiptsOf(String room) => _receipts[room] ?? const {};

  // ---- what replaces the composer (C13) ----
  OcGate? gate(String room) {
    if (guest) return OcGate.signIn;
    final pm = OcRoomIds.pmUid(room);
    if (pm != null) {
      final st = rels[pm]?.status;
      if (st == ApiPmRelStatus.pendingOut) return OcGate.waiting;
      if (st == ApiPmRelStatus.blocked) return OcGate.blocked;
      if (st != ApiPmRelStatus.accepted) return OcGate.closed;
    }
    if (!canPost) return OcGate.readOnly;
    if (mutedNow) return OcGate.muted;
    if (room == OcRoomIds.lounge && _config.config?.chat.loungeTeamOnly == true && !canEdit) return OcGate.teamOnly;
    final g = groupOf(room);
    if (g != null && !canEdit) {
      if (g.status == ApiGroupStatus.invited) return OcGate.invited;
      if (g.status == ApiGroupStatus.requested) return OcGate.requested;
      if (g.status != ApiGroupStatus.member) return g.join == ApiGroupJoin.open ? OcGate.join : OcGate.ask;
      if (g.canPost) return null;   // (the server's word: admins never have to answer the questions)
      if (!g.answered) return OcGate.answer;
      return g.kind == ApiGroupKind.channel ? OcGate.channel : g.post == ApiGroupPost.admins ? OcGate.adminsOnly : OcGate.readOnly;
    }
    return null;
  }

  // ---- the team (H1, H2) ----
  /// help chats waiting for an answer: the member wrote last
  List<String> get waitingThreads => [for (final e in threads.entries) if (e.value.lastBy != null && e.value.lastBy == e.key) e.key];

  /// open a member's help chat: load it the first time (`thread`)
  Future<void> loadThread(String member) async {
    final room = OcRoomIds.sup(member);
    if (_msgs.containsKey(room)) return;
    final r = await locator<ApiService>().api.thread(ApiThreadInput(uid: member));
    _mergeProfiles(r.profiles);
    if (_keeps) {
      _msgs[room] = [];   // (opened: its messages are read back from the phone)
      await _storeAndShow(r.list);
      return;
    }
    _msgs[room] = List.of(r.list);
    _changed();
  }

  bool isMuted(String? person) => person != null && _modMuted[person] == true;

  /// mute / unmute a member everywhere (no end date; timed mutes and bans are in the back office)
  Future<void> muteMember(String person, bool on) async {
    await locator<ApiService>().api.mute(ApiMuteInput(uid: person, on: on));
    _modMuted = {..._modMuted, person: on}..removeWhere((_, v) => !v);
    _changed();
  }

  /// signed out: forget everything, also the copy kept for this account
  Future<void> signedOut() async {
    _e2ee.stop();
    _clear();
    _listReady = false;
    _states.clear();
    _pendingChanges.clear();
    _deletedForMe = {};
    _marks.reset();
    _saved.reset();
    try {
      await _sync.forget();
    } catch (e) {
      _log.warn('chat: phone database not emptied', e);
    }
    await _storage.write('${OcStorageKeys.hello}me', null);
  }

  void _clear() {
    _hello = null;
    _pins.clear();
    fromKept = false;
    dataAt = null;
    profiles.clear();
    _msgs.clear();
    rels.clear();
    groups = const [];
    _noneLeaving();
    _peers.clear();
    _receipts.clear();
    threads.clear();
    mutedRooms = {};
    _changed();
  }
}
