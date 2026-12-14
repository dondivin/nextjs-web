import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_storage_keys.dart';
import '../models/chat_room.dart';
import '../utils/message_rules.dart';
import '../utils/format.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'config_service.dart';
import 'media_service.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'session_service.dart';
import 'storage_service.dart';

/// Everything the chat knows, built from the stream (docs/CHAT-MOBILE-API.md §7): `hello` replaces it all, then every
/// event updates it. Conversations, messages, people, who is online and typing, requests, receipts, matches.
/// Unread counts come from the last message seen per room, kept on the phone (API §12). The last `hello` is kept too,
/// so the list shows offline. Screens read it; nothing else keeps chat data.
class ChatService with ListenableServiceMixin, WidgetsBindingObserver {
  ChatService() {
    listenToReactiveValues([_version]);
    WidgetsBinding.instance.addObserver(this);
    awayAt = DateTime.tryParse(_storage.read(OcStorageKeys.awayAt) ?? '');
  }

  // ---- J2 while you were away: when the app last went to the background ----
  DateTime? awayAt;

  /// away this long before the catch-up shows
  static const awayEnough = Duration(minutes: 20);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      final now = DateTime.now();
      if (awayAt == null || awayAt!.isBefore(now.subtract(const Duration(seconds: 5)))) {
        unawaited(_storage.write(OcStorageKeys.awayAt, now.toIso8601String()));
      }
    } else if (state == AppLifecycleState.resumed) {
      awayAt = DateTime.tryParse(_storage.read(OcStorageKeys.awayAt) ?? '');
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

  final _version = ReactiveValue<int>(0);
  StreamSubscription<ApiStreamEvent>? _sub;

  // ---- state (replaced by each hello) ----
  ApiHelloEvent? _hello;
  final profiles = <String, ApiProfile>{};
  final _msgs = <String, List<ApiMessage>>{};
  final rels = <String, ApiPmRel>{};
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
  String? get uid => _hello?.uid;
  bool get staff => _hello?.staff ?? false;
  bool get canEdit => _hello?.canEdit ?? false;
  bool get canPost => _canPost;
  bool get guest => uid == null;
  bool get rulesAccepted => _hello?.rulesAccepted ?? false;
  ApiPerms? get perms => _hello?.perms;
  ApiMe? get me => _hello?.me;
  List<ApiMatch> get matches => _matches ?? _config.config?.matches ?? const [];

  /// the messages of a conversation (app id), oldest first
  List<ApiMessage> messages(String room) => _msgs[room] ?? const [];

  /// bumped on every change: views rebuild on it
  int get version => _version.value;

  /// Start following the stream (once, at start-up), with the copy kept on the phone until `hello` arrives.
  void attach() {
    _sub ??= _live.events.listen(_onEvent);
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
          _putMessage(e.m);
          _delivered(e.m);
          // a goal just now (not one sent again): the open match room shows the goal moment
          if (fresh && e.m.ev != null && const {ApiMatchEventK.goal, ApiMatchEventK.own, ApiMatchEventK.pen}.contains(e.m.ev!.k) && e.m.ev!.off != true) {
            _goals.add((room: room, message: e.m));
          }
        case ApiPeersDeltaEvent():
          for (final c in e.del) {
            _peers.remove(c);
          }
          for (final p in e.set) {
            _peers[p.c] = p;
          }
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
    _changed();
  }

  void _applyHello(ApiHelloEvent h, {required bool kept, DateTime? at}) {
    // signed in here, but the server sees a guest: the sign-in ended on the server (expired, revoked)
    if (!kept && h.uid == null && locator<SessionService>().signedIn) {
      unawaited(locator<SessionService>().ended(byServer: true));
      return;
    }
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
    _msgs.clear();
    rels
      ..clear()
      ..addEntries(h.pms.map((r) => MapEntry(r.uid, r)));
    groups = h.groups;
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
    for (final m in h.messages) {
      _append(m.room, m);
    }
    for (final m in h.myDm) {
      final room = OcRoomIds.app(m.room, uid: h.uid, staff: h.staff);
      if (room != null) _append(room, m);
    }
    h.pmMsgs.forEach((other, list) => _msgs[OcRoomIds.pm(other)] = List.of(list));
    h.gMsgs.forEach((id, list) => _msgs[OcRoomIds.group(id)] = List.of(list));
    for (final r in h.receipts) {
      _putReceipt(r);
    }
    _seen = _readSeen();
    if (!kept) {
      unawaited(_keep(h));
      if (!guest && !staff) unawaited(_loadMuted());
    }
    _changed();
  }

  void _append(String room, ApiMessage m) => (_msgs[room] ??= []).add(m);

  /// a new or changed message: replace it (same id or clientId), remove it when deleted, else add it in time order
  void _putMessage(ApiMessage m) {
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
      list[i] = m;
      return;
    }
    var at = list.length;
    while (at > 0 && list[at - 1].ts > m.ts) {
      at--;
    }
    list.insert(at, m);
  }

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
      groups = r.groups;
      r.gMsgs.forEach((id, list) => _msgs[OcRoomIds.group(id)] = List.of(list));
      // rooms I can't read any more: forget their messages
      final readable = {for (final g in r.groups) if (g.canRead) OcRoomIds.group(g.id)};
      _msgs.removeWhere((k, _) => OcRoomIds.groupId(k) != null && !readable.contains(k));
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
  Set<String> get onlineIds => {for (final p in _peers.values) if (!_isMe(p)) ?_peerId(p)}..remove(uid);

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
    for (final m in matches) {
      list.add(OcRoom(id: m.id, kind: OcRoomKind.match, title: _config.t('chat.matchTitle', {'home': m.home, 'away': m.away}), match: m));
    }
    return list;
  }

  String get _agentName => _config.config?.agentName ?? agent?.profile.name ?? _config.config?.siteName ?? _config.t('chat.partnerTag');

  bool _inTab(OcRoom r, OcRoomFilter f, int unread) => switch (f) {
        OcRoomFilter.all => !r.isMatch,
        OcRoomFilter.matches => r.isMatch,
        OcRoomFilter.live => r.isMatch && r.live,
        OcRoomFilter.upcoming => r.isMatch && r.match!.status == ApiMatchStatus.upcoming,
        OcRoomFilter.groups => r.kind == OcRoomKind.group,
        OcRoomFilter.unread => unread > 0,
      };

  /// The rows of a tab, in the list's order: help chat, lounge, (live matches), then newest activity first.
  List<OcRoomRow> rows(OcRoomFilter filter) {
    final all = [for (final r in rooms) row(r)];
    final hidden = archived, pins = pinned;
    final list = [for (var i = 0; i < all.length; i++) if (!hidden.contains(all[i].room.id) && _inTab(all[i].room, filter, all[i].unread)) (all[i], i)];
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
  OcRoomPicture personPicture(String id) {
    final p = profiles[id];
    return (name: nameOf(id), gradient: p?.gradient ?? p?.color, photo: _file(p?.avatarUrl), online: isOnline(id));
  }

  OcRoomPicture roomPicture(OcRoom r) => switch (r.kind) {
        OcRoomKind.pm || OcRoomKind.sup => personPicture(r.uid!),
        OcRoomKind.support => (name: r.title, gradient: agent?.profile.gradient, photo: _file(agent?.profile.avatarUrl), online: isOnline(r.uid)),
        OcRoomKind.group => (name: r.title, gradient: r.group!.gradient, photo: _file(r.group!.photo), online: false),
        OcRoomKind.lounge || OcRoomKind.match => (name: r.title, gradient: null, photo: null, online: false),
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

  Future<void> setPin(String room, bool on) => _prefs(ApiChatPrefsInput(room: room, pin: on));
  Future<void> setArchive(String room, bool on) => _prefs(ApiChatPrefsInput(room: room, archive: on));

  Future<void> _prefs(ApiChatPrefsInput input) async {
    final r = await locator<ApiService>().api.chatPrefs(input);
    _pinned = r.pinned;
    _archived = r.archived.toSet();
    _changed();
  }

  // ---- J1 the teams I follow (on the account: `hello.me.teams`, `my-teams`): their matches come first ----
  List<String>? _teams;
  List<String> get myTeams => _teams ?? me?.teams ?? const [];
  bool follows(ApiMatch m) => myTeams.contains(m.home) || myTeams.contains(m.away);

  Future<void> setMyTeams(List<String> teams) async {
    final r = await locator<ApiService>().api.myTeams(ApiMyTeamsInput(teams: teams));
    _teams = r.teams;
    _changed();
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
    final r = await locator<ApiService>().api.chatFolders(ApiChatFoldersInput(folders: [for (final f in list) ApiChatFoldersInputFoldersItem(id: f.id, name: f.name, rooms: f.rooms)]));
    _folders = r.folders;
    _changed();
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

  /// live matches (the Live tab's count)
  int get liveCount => matches.where((m) => m.status == ApiMatchStatus.live).length;

  /// messages from others after the last one I saw (match events don't count)
  int unread(String room) {
    final seen = _seen[room] ?? 0;
    return messages(room).where((m) => m.ts > seen && m.by != uid && m.ev == null).length;
  }

  /// I saw this conversation up to its last message
  Future<void> markSeen(String room) async {
    final list = messages(room);
    final last = list.isEmpty ? threads[OcRoomIds.supUid(room) ?? '']?.lastTs : list.last.ts;
    if (last == null || (_seen[room] ?? 0) >= last) return;
    _seen[room] = last;
    _changed();
    await _storage.write(OcStorageKeys.seen + (uid ?? 'guest'), jsonEncode(_seen));
  }

  /// One row: preview line (first that applies: typing · latest reaction · group not readable · waiting · event ·
  /// last message · hint), time, unread, my tick (as the website, API §12).
  OcRoomRow row(OcRoom r) {
    final msgs = messages(r.id);
    var last = msgs.isEmpty ? null : msgs.last;
    var ts = last?.ts ?? 0, unreadN = unread(r.id);
    String? threadText;
    if (last == null && r.kind == OcRoomKind.sup) {
      final th = threads[r.uid];
      if (th != null && th.lastTs > 0) {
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
      final text = invited ? t('groups.invitedShort') : g.status == ApiGroupStatus.requested ? t('groups.requestedShort') : (g.description.isNotEmpty ? g.description : t('groups.membersOnly'));
      return OcRoomRow(room: r, preview: text, previewKind: invited ? OcPreviewKind.invite : OcPreviewKind.hint, ts: ts, muted: muted, here: here);
    }
    if (typing.isNotEmpty) {
      final text = typing.length == 1 ? t('chat.isTyping', {'name': nameOf(typing.first)}) : t('chat.peopleTyping', {'n': typing.length});
      return OcRoomRow(room: r, preview: text, previewKind: OcPreviewKind.typing, ts: ts, unread: unreadN, online: online, muted: muted, here: here);
    }
    if (reaction != null) {
      return OcRoomRow(room: r, preview: _reactionLine(reaction, r), ts: reaction.lr!.at, unread: unreadN, online: online, muted: muted, here: here);
    }
    String preview;
    var kind = OcPreviewKind.normal;
    OcTick? tick;
    if (threadText != null) {
      preview = threadText;
    } else if (last == null) {
      kind = OcPreviewKind.hint;
      preview = switch (r.kind) {
        OcRoomKind.group => g!.description.isNotEmpty ? g.description : t(g.members == 1 ? 'groups.sub1' : 'groups.sub', {'kind': t('groups.kind.${g.kind.wire}'), 'n': g.members}),
        OcRoomKind.support => t('chat.agentHint'),
        OcRoomKind.pm || OcRoomKind.sup => t('chat.noMessages'),
        OcRoomKind.lounge => t('chat.loungeHint'),
        OcRoomKind.match => r.match!.status == ApiMatchStatus.upcoming ? t('chat.starts', {'time': kickoff(r.match!)}) : (r.match!.league ?? t('chat.eventRoom')),
      };
    } else if (shielded(r.id) && spoiler(last)) {
      kind = OcPreviewKind.hint;
      preview = t('app.shieldHidden');
    } else if (last.ev != null) {
      preview = eventLine(last.ev!);
    } else {
      final text = messagePreview(last);
      if (last.by == uid) {
        preview = t('chat.lastByYou', {'text': text});
        tick = tickOf(r.id, last);
      } else {
        preview = r.isPerson ? text : t('chat.lastBy', {'name': nameOf(last.by), 'text': text});
      }
    }
    return OcRoomRow(room: r, preview: preview, previewKind: kind, ts: ts, unread: unreadN, tick: tick, online: online, muted: muted, here: here);
  }

  // ---- the goal moment: goals as they come in live ----
  final _goals = StreamController<({String room, ApiMessage message})>.broadcast(sync: true);
  Stream<({String room, ApiMessage message})> get goals => _goals.stream;

  // ---- I5 saved messages (this phone: the server keeps texts encrypted, so it can't hold a copy) ----
  List<OcSaved>? _saved;
  List<OcSaved> get saved => _saved ??= [
        for (final x in (jsonDecode(_storage.read(OcStorageKeys.saved) ?? '[]') as List).cast<Map<String, Object?>>()) OcSaved.fromJson(x),
      ];

  bool isSaved(String messageId) => saved.any((x) => x.message.id == messageId);

  /// a message that can be kept: sent, not a match event, not locked or expired
  bool canSave(ApiMessage m) => !m.id.startsWith('local-') && m.ev == null && m.locked == null && m.expired == null;

  Future<void> setSaved(String room, ApiMessage m, bool on) async {
    final list = saved.where((x) => x.message.id != m.id).toList();
    if (on) {
      list.insert(0, OcSaved(room: room, roomTitle: rooms.where((r) => r.id == room).firstOrNull?.title ?? '', author: nameOf(m.by), message: m, savedAt: DateTime.now().millisecondsSinceEpoch));
    }
    _saved = list;
    _changed();
    await _storage.write(OcStorageKeys.saved, jsonEncode([for (final x in list) x.toJson()]));
  }

  // ---- J4 hide someone's messages in one room (this phone only, after a report) ----
  Map<String, Set<String>>? _hiddenBy;
  Map<String, Set<String>> get _hidden => _hiddenBy ??= {
        for (final e in (jsonDecode(_storage.read(OcStorageKeys.hiddenBy) ?? '{}') as Map).entries) e.key as String: {for (final x in e.value as List) x as String},
      };

  bool hidesAuthor(String room, String? uid) => uid != null && (_hidden[room]?.contains(uid) ?? false);

  Future<void> hideAuthor(String room, String uid, bool on) async {
    final set = _hidden.putIfAbsent(room, () => <String>{});
    on ? set.add(uid) : set.remove(uid);
    notifyListeners();
    await _storage.write(OcStorageKeys.hiddenBy, jsonEncode({for (final e in _hidden.entries) if (e.value.isNotEmpty) e.key: e.value.toList()}));
  }

  // ---- J3 spoiler shield (this phone only) ----
  Set<String>? _shield;
  final _revealed = <String>{};

  Set<String> get _shieldRooms => _shield ??= {
        for (final x in (jsonDecode(_storage.read(OcStorageKeys.shield) ?? '[]') as List)) x as String,
      };

  /// the room's scores and goal words are blurred until tapped
  bool shielded(String room) => _shieldRooms.contains(room);

  Future<void> setShield(String room, bool on) async {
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

  /// the text of a message in one line: its text, else "Photo" / "Voice message · 0:12"
  String messagePreview(ApiMessage m) {
    if (m.ev != null) return eventLine(m.ev!);
    if (m.text.isNotEmpty) return m.text.replaceAll('\n', ' ');
    if (m.sticker != null) return _config.t('chat.sticker');
    final kind = m.image != null || m.expired == ApiReplyRefKind.photo ? 'photo' : m.voice != null || m.expired == ApiReplyRefKind.voice ? 'voice' : m.locked?.kind.wire;
    if (kind == 'photo') return _config.t('chat.photo');
    if (kind == 'voice') {
      final d = m.voice?.dur;
      return d == null ? _config.t('chat.voice') : '${_config.t('chat.voice')} · ${OcFormat.duration(d)}';
    }
    return '';
  }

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

  static const reactions = {'goal': '⚽', 'fire': '🔥', 'laugh': '😂', 'clap': '👏', 'wow': '😮'};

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
    final emoji = reactions[x.k] ?? '';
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
    await locator<ApiService>().api.pmPolicy(ApiPmPolicyInput(policy: policy));
    final h = _hello;
    if (h != null) _hello = ApiHelloEvent.fromJson({...h.toJson(), 'me': {...?h.me?.toJson(), 'pmPolicy': policy.wire}});
    _changed();
  }

  /// F2: my name and colours (or back to colours from a photo); the stream sends everyone the new profile
  Future<void> saveProfile({String? name, String? gradient, bool removePhoto = false}) async {
    await locator<ApiService>().api.profile(ApiProfileInput(name: name, gradient: gradient, removePhoto: removePhoto ? true : null));
    final me = uid;
    if (me != null) {
      final p = profiles[me];
      profiles[me] = ApiProfile.fromJson({...?p?.toJson(), 'name': name ?? p?.name ?? '', 'gradient': ?(gradient ?? p?.gradient), if (removePhoto) 'avatarUrl': null});
    }
    if (name != null) await locator<SessionService>().renamed(name);
    _changed();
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

  Future<void> _keep(ApiHelloEvent h) async {
    try {
      await _storage.write(_keptKey, jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'hello': h.toJson()}));
    } catch (e) {
      _log.warn('chat: list not kept', e);
    }
  }

  /// Show the last list kept on the phone for whoever is signed in (until `hello` comes, or when offline).
  void _useKept() {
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

  // =====================================================================================================
  // Conversation (C1–C4, C10, C14)
  // =====================================================================================================

  final _states = <String, OcSendState>{};
  final _drafts = <String, ({String room, String text, String? replyTo, OcPickedPhoto? photo, OcRecording? voice, String? batch, String? sticker})>{};
  final _slowUntil = <String, DateTime>{};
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

  /// The rules (API §10) for [text] in [room]: the problem as a translated text, or null.
  String? problem(String room, String text) {
    final g = groupOf(room);
    final r = OcMessageRules.check(
      text,
      maxLength: maxLength,
      team: canEdit,
      muted: mutedNow,
      shared: shared(room),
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

  /// Send a text: it shows at once (pending) and is replaced by the server's copy (same clientId).
  /// Throws the server's error (the message stays, marked failed, with Retry).
  Future<void> send(String room, String text, {ApiMessage? replyTo}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final clientId = 'a${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';
    final now = DateTime.now().millisecondsSinceEpoch;
    final reply = replyTo == null ? null : ApiReplyRef(id: replyTo.id, by: replyTo.by, text: messagePreview(replyTo));
    final local = ApiMessage(id: 'local-$clientId', by: uid, text: clean, ts: now, room: room, reply: reply, reactions: const {}, clientId: clientId);
    (_msgs[room] ??= []).add(local);
    _states[clientId] = OcSendState.pending;
    _drafts[clientId] = (room: room, text: clean, replyTo: replyTo?.id, photo: null, voice: null, batch: null, sticker: null);
    _last[room] = (clean, DateTime.now());
    await markSeen(room);
    _changed();
    await _deliver(clientId);
  }

  /// C6 a photo (with an optional caption): shown at once from the phone's copy, then uploaded
  Future<void> sendPhoto(String room, OcPickedPhoto photo, {String caption = '', ApiMessage? replyTo, String? batch}) => _sendMedia(room, caption.trim(), replyTo, photo: photo, batch: batch);

  /// several photos sent together (an album: the server lets them through slow mode as one post); the caption goes
  /// with the first
  Future<void> sendAlbum(String room, List<OcPickedPhoto> photos, {String caption = ''}) async {
    final batch = 'b${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    Object? first;
    for (var i = 0; i < photos.length; i++) {
      try {
        await sendPhoto(room, photos[i], caption: i == 0 ? caption : '', batch: photos.length > 1 ? batch : null);
      } catch (e) {
        first ??= e;   // (the others still go; each failed one keeps its Retry)
      }
    }
    if (first != null) throw first;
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

  /// C5 a voice message
  Future<void> sendVoice(String room, OcRecording voice, {ApiMessage? replyTo}) => _sendMedia(room, '', replyTo, voice: voice);

  Future<void> _sendMedia(String room, String text, ApiMessage? replyTo, {OcPickedPhoto? photo, OcRecording? voice, String? batch, String? sticker}) async {
    final clientId = 'a${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';
    final reply = replyTo == null ? null : ApiReplyRef(id: replyTo.id, by: replyTo.by, text: messagePreview(replyTo));
    final local = ApiMessage(
      id: 'local-$clientId',
      by: uid,
      text: text,
      ts: DateTime.now().millisecondsSinceEpoch,
      room: room,
      reply: reply,
      reactions: const {},
      clientId: clientId,
      // (the phone's copy as the preview: no address yet)
      image: photo == null ? null : ApiChatImage(url: '', w: photo.width, h: photo.height, thumb: 'data:${photo.upload.contentType ?? 'image/jpeg'};base64,${base64Encode(photo.upload.bytes)}'),
      voice: voice == null ? null : ApiVoiceInfo(url: '', dur: voice.seconds, peaks: voice.peaks),
      sticker: sticker,
    );
    (_msgs[room] ??= []).add(local);
    _states[clientId] = OcSendState.pending;
    _drafts[clientId] = (room: room, text: text, replyTo: replyTo?.id, photo: photo, voice: voice, batch: batch, sticker: sticker);
    await markSeen(room);
    _changed();
    await _deliver(clientId);
  }

  /// try a failed message again
  Future<void> retry(ApiMessage m) async {
    final id = m.clientId;
    if (id == null || _states[id] != OcSendState.failed) return;
    _states[id] = OcSendState.pending;
    _changed();
    await _deliver(id);
  }

  /// forget a failed message
  void discard(ApiMessage m) {
    final id = m.clientId;
    if (id == null) return;
    _states.remove(id);
    _drafts.remove(id);
    for (final list in _msgs.values) {
      list.removeWhere((x) => x.clientId == id && x.id.startsWith('local-'));
    }
    _changed();
  }

  Future<void> _deliver(String clientId) async {
    final d = _drafts[clientId];
    if (d == null) return;
    try {
      final t = _target(d.room, d.text, clientId, d.replyTo);
      final reply = d.replyTo == null ? null : jsonEncode({'id': d.replyTo});
      final api = locator<ApiService>().api;
      final String id;
      if (d.photo != null) {
        id = (await api.image(file: d.photo!.upload, text: d.text.isEmpty ? null : d.text, room: t.room, pmTo: t.pmTo, dmTo: t.dmTo, clientId: clientId, reply: reply, batch: d.batch)).id;
      } else if (d.sticker != null) {
        id = (await api.stickerSend(ApiStickerSendInput(url: d.sticker!, room: t.room, pmTo: t.pmTo, dmTo: t.dmTo, clientId: clientId, reply: d.replyTo == null ? null : ApiStickerSendInputReply(id: d.replyTo!)))).id;
      } else if (d.voice != null) {
        id = (await api.voice(file: d.voice!.upload, duration: d.voice!.seconds.toStringAsFixed(1), peaks: jsonEncode(d.voice!.peaks), room: t.room, pmTo: t.pmTo, dmTo: t.dmTo, clientId: clientId, reply: reply)).id;
      } else {
        id = (await api.send(t)).id;
      }
      final r = (id: id);
      _states.remove(clientId);
      _drafts.remove(clientId);
      // the stream's copy may have come first; else give the local one its real id until it does
      final list = _msgs[d.room];
      final i = list?.indexWhere((x) => x.clientId == clientId && x.id.startsWith('local-')) ?? -1;
      if (i >= 0) list![i] = ApiMessage.fromJson({...list[i].toJson(), 'id': r.id});
      if (shared(d.room) && !canEdit) {
        final s = _config.config?.chat.slowSeconds ?? 0;
        if (s > 0) _slowUntil[d.room] = DateTime.now().add(Duration(seconds: s));
      }
      _changed();
    } catch (e) {
      _states[clientId] = OcSendState.failed;
      _changed();
      rethrow;
    }
  }

  /// React (one per person; the same again removes it). Shown at once; the server's copy follows.
  Future<void> react(ApiMessage m, String key) async {
    final me = uid;
    if (me == null) return;
    final on = m.reactions[key]?[me] != true;
    final next = <String, Map<String, bool>>{};
    m.reactions.forEach((k, who) {
      final keep = Map.of(who)..remove(me);
      if (keep.isNotEmpty) next[k] = keep;
    });
    if (on) (next[key] ??= {})[me] = true;
    _replace(m, {'reactions': next});
    try {
      await locator<ApiService>().api.react(ApiReactInput(id: m.id, key: ApiReactInputKey.fromJson(key), on: on));
    } catch (e) {
      _replace(m, {'reactions': m.reactions});
      rethrow;
    }
  }

  void _replace(ApiMessage m, Map<String, Object?> changes) {
    for (final list in _msgs.values) {
      final i = list.indexWhere((x) => x.id == m.id);
      if (i >= 0) {
        list[i] = ApiMessage.fromJson({...list[i].toJson(), ...changes});
        _changed();
        return;
      }
    }
  }

  Future<void> remove(ApiMessage m) => locator<ApiService>().api.remove(ApiRemoveInput(id: m.id));

  /// how long after sending my message can still be changed (the server's limit)
  static const editWindow = Duration(hours: 48);

  /// my own message, sent, not a forwarded copy or a match event, with text (or a photo caption), within 48 hours
  bool canChange(ApiMessage m) =>
      m.by != null && m.by == uid && !m.id.startsWith('local-') && m.fwd != true && m.ev == null && m.voice == null && m.locked == null &&
      (m.text.isNotEmpty || m.image != null) && DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(m.ts)) < editWindow;

  /// change my message's text; shown at once (everyone else gets it with the `msg` event)
  Future<void> edit(ApiMessage m, String text) async {
    final r = await locator<ApiService>().api.edit(ApiEditInput(id: m.id, text: text));
    if (r.edited == null) return;
    _putMessage(ApiMessage.fromJson({...m.toJson(), 'text': text, 'edited': r.edited}));
    _changed();
  }

  /// J4: report with why (and a line for the team); the author never learns who
  Future<void> report(ApiMessage m, {ApiReportInputReason? reason, String? note}) async {
    await locator<ApiService>().api.report(ApiReportInput(id: m.id, reason: reason, note: note == null || note.trim().isEmpty ? null : note.trim()));
    myReports = {...myReports, m.id};
    _changed();
  }

  /// copy a message to up to 5 chats; the result says which failed and why
  Future<ApiForwardResult> forward(ApiMessage m, List<String> to) => locator<ApiService>().api.forward(ApiForwardInput(id: m.id, to: to));

  /// older messages exist (until `history` says there are none)
  bool hasOlder(String room) => !_complete.contains(room) && messages(room).where((m) => !m.id.startsWith('local-')).isNotEmpty;

  /// load 40 older messages; false = none left
  Future<bool> loadOlder(String room) async {
    final list = messages(room).where((m) => !m.id.startsWith('local-')).toList();
    if (list.isEmpty || _complete.contains(room)) return false;
    final r = await locator<ApiService>().api.history(ApiHistoryInput(room: room, before: list.first.ts));
    _mergeProfiles(r.profiles);
    final have = {for (final m in messages(room)) m.id};
    final older = r.list.where((m) => !have.contains(m.id)).toList();
    _msgs[room] = [...older, ...messages(room)];
    if (!r.more || older.isEmpty) _complete.add(room);
    _changed();
    return r.more;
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
    await markSeen(room);
    if (!_wantsReceipts(room)) return;
    final theirs = messages(room).where((m) => m.by != uid && m.ev == null && !m.id.startsWith('local-'));
    if (theirs.isEmpty) return;
    _queueReceipt(room, ApiReceiptInputItemsItemKind.read, theirs.last.ts);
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
    if (!rulesAccepted && !canEdit) return OcGate.rules;
    if (room == OcRoomIds.lounge && _config.config?.chat.loungeTeamOnly == true && !canEdit) return OcGate.teamOnly;
    final g = groupOf(room);
    if (g != null && !canEdit) {
      if (g.status == ApiGroupStatus.invited) return OcGate.invited;
      if (g.status == ApiGroupStatus.requested) return OcGate.requested;
      if (g.status != ApiGroupStatus.member) return g.join == ApiGroupJoin.open ? OcGate.join : OcGate.ask;
      if (g.canPost) return null;   // (the server's word: admins never have to answer the questions)
      if (!g.answered) return OcGate.answer;
      return g.kind == ApiGroupKind.channel ? OcGate.channel : OcGate.readOnly;
    }
    return null;
  }

  /// join an open group, or ask to join
  Future<void> join(String groupId) async {
    await locator<ApiService>().api.groupJoin(ApiGroupJoinInput(id: groupId));
    await refreshGroups();
  }

  /// the rules were accepted (A9): no gate any more
  void rulesDone() {
    final h = _hello;
    if (h == null) return;
    _hello = ApiHelloEvent.fromJson({...h.toJson(), 'rulesAccepted': true});
    _changed();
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
    _clear();
    await _storage.write('${OcStorageKeys.hello}me', null);
  }

  void _clear() {
    _hello = null;
    fromKept = false;
    dataAt = null;
    profiles.clear();
    _msgs.clear();
    rels.clear();
    groups = const [];
    _peers.clear();
    _receipts.clear();
    threads.clear();
    mutedRooms = {};
    _changed();
  }
}
