import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../constants/oc_features.dart';
import '../../../services/call_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/match_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/data_service.dart';
import '../../../services/media_service.dart';
import '../../../services/config_service.dart';
import '../../../services/e2ee/oc_sealed.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/live_service.dart';
import '../../../services/room_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/format.dart';
import '../../../utils/match_clock.dart';
import '../../../utils/gradient.dart';
import '../../widgets/common/oc_composer.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../widgets/common/oc_prediction_card.dart';
import '../../widgets/common/oc_sticker.dart';
import '../photo_editor/photo_editor_viewmodel.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_message_parts.dart';
import '../../widgets/common/oc_toast.dart';
import 'conversation_items.dart';

/// C1 Conversation (every kind of chat), with C2 message menu, C3 reply, C4 composer, C11 match header, C13 gates.
class ConversationViewModel extends ReactiveViewModel with OcTexts {
  ConversationViewModel({required this.roomId, int? fromMinute, this.searchFor, this.atMessage}) : travelMin = fromMinute;

  final String roomId;

  /// opened from a message found by the search: the search open with these words, on that message
  final String? searchFor, atMessage;
  final chat = locator<ChatService>();
  final _e2ee = locator<E2eeService>();
  final _live = locator<LiveService>();
  final _config = locator<ConfigService>();
  final _nav = locator<NavigationService>();
  final _dialogs = locator<DialogService>();
  final _toast = locator<ToastService>();

  final text = TextEditingController();
  final focus = FocusNode();
  Timer? _typing, _tick;
  StreamSubscription<void>? _e2eeSub;
  bool _typingSent = false;

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _config, _media, _data];

  /// the room as the list knows it; null when it's gone (left, closed)
  OcRoom? get room => chat.rooms.where((r) => r.id == roomId).firstOrNull;

  /// unread when the chat was opened: where "New messages" goes
  int _seenAtOpen = 0;
  int _countAtOpen = 0;

  // ---- open / close ----
  Future<void> open() async {
    if (searchFor case final q? when q.trim().length >= 2) unawaited(_openOnResult(q));
    // opened from the person's page (Search): the search bar, empty, ready for words
    if (searchFor case final q? when q.trim().isEmpty) startSearch();
    final list = chat.messages(roomId);
    _countAtOpen = chat.unread(roomId);
    _seenAtOpen = _countAtOpen > 0 && list.length > _countAtOpen ? list[list.length - _countAtOpen - 1].ts : 0;
    // the team opens a member's help chat: load it the first time
    final member = OcRoomIds.supUid(roomId);
    if (member != null) {
      try {
        await chat.loadThread(member);
      } on OcError catch (e) {
        _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
      }
    }
    chat.addListener(_onChange);
    _e2eeSub = _e2ee.opened.listen((_) => rebuildUi());
    if (OcRoomIds.pmUid(roomId) case final pm?) unawaited(_e2ee.check(pm));
    unawaited(loadPoll());
    _data.watch();
    text.addListener(_onTyping);
    text.addListener(_onMention);
    _goalSub = chat.goals.listen(_onGoal);
    unawaited(_live.setRoom(roomId));
    await chat.markRead(roomId);
    // slow mode count-down on the Send button
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      // a voice message has a longest length (the server refuses a longer one): at the limit it is sent as it is
      final max = _config.config?.chat.voiceMax ?? 120;
      if (recording && _media.recordedSeconds >= max) {
        _toast.show(t('app.recordLimit', {'n': max}));
        unawaited(sendRecording());
      }
      if (chat.slowLeft(roomId) > 0 || _slowShown > 0) {
        _slowShown = chat.slowLeft(roomId);
        rebuildUi();
      }
    });
  }

  int _slowShown = 0;
  int _lastCount = 0;

  /// new messages while the chat is on screen: read
  void _onChange() {
    final n = chat.messages(roomId).length;
    if (n != _lastCount) {
      _lastCount = n;
      unawaited(chat.markRead(roomId));
    }
  }

  // ---- I2 who wins: the match room's prediction poll ----
  ApiPredictionMatch? poll;
  bool pollClosed = false;

  Future<void> loadPoll() async {
    final mt = room?.match;
    if (mt == null) return;
    try {
      poll = await locator<MatchService>().poll(mt.id);
      rebuildUi();
    } on OcError {
      // (no poll: the card just doesn't show)
    }
  }

  /// open until kick-off; afterwards only for those who voted
  bool get showPoll => poll != null && !pollClosed && (poll!.open || poll!.mine != null);

  bool get _hasDraw {
    final mt = room?.match;
    return mt != null && (mt.sport == 'football' || (mt.px ?? 0) > 0 || (mt.ox ?? 0) > 0);
  }

  List<OcPollOption> get pollOptions {
    final pl = poll, mt = room?.match;
    if (pl == null || mt == null) return const [];
    double share(int n) => pl.total == 0 ? 0 : n / pl.total;
    OcPollOption o(ApiPredictionMatchMine k, String label, int n) =>
        OcPollOption(id: k.wire, label: label, share: share(n), mine: pl.mine == k, right: pl.winner == k);
    return [
      o(ApiPredictionMatchMine.home, mt.home, pl.home),
      if (_hasDraw) o(ApiPredictionMatchMine.draw, t('app.oddDraw'), pl.draw),
      o(ApiPredictionMatchMine.away, mt.away, pl.away),
    ];
  }

  String get pollCaption => poll?.open == true ? t('app.pollOpen') : t('app.pollClosed');

  /// "1,207 votes · +10 if you're right" / "You were right · +10"
  String get pollFooter {
    final pl = poll;
    if (pl == null) return '';
    final votes = t(pl.total == 1 ? 'app.votes1' : 'app.votesN', {'n': OcFormat.count(pl.total)});
    return switch (pl.result) {
      ApiPredictionMatchResult.right => '$votes · ${t('app.pollRight')}',
      ApiPredictionMatchResult.wrong => '$votes · ${t('app.pollWrong')}',
      _ => '$votes · ${t('app.pollPoints')}',
    };
  }

  Future<void> vote(String pick) async {
    final mt = room?.match;
    if (mt == null) return;
    try {
      poll = await locator<MatchService>().predict(mt.id, ApiPredictionMatchMine.fromJson(pick));
      rebuildUi();
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  void closePoll() {
    pollClosed = true;
    rebuildUi();
  }

  void openPredictions() => _nav.navigateToPredictionsView();

  // ---- the goal moment: a goal while I'm in its match room (not behind the spoiler shield) ----
  StreamSubscription<({String room, ApiMessage message})>? _goalSub;
  Timer? _goalTimer;
  ApiMessage? goalMoment;

  void _onGoal(({String room, ApiMessage message}) g) {
    if (g.room != roomId || shield || travelMin != null) return;
    goalMoment = g.message;
    _goalTimer?.cancel();
    _goalTimer = Timer(const Duration(seconds: 8), closeGoal);
    rebuildUi();
  }

  void closeGoal() {
    _goalTimer?.cancel();
    goalMoment = null;
    rebuildUi();
  }

  /// "Dahl, 58'"
  String get goalWho {
    final ev = goalMoment?.ev;
    if (ev == null) return '';
    return [if (ev.player != null) ev.player!, OcFormat.minute(ev.min, ev.x)].join(', ');
  }

  /// "Harbour City 2–1" (the score after it, when the row carries it)
  String get goalLine {
    final ev = goalMoment?.ev;
    if (ev == null) return '';
    final sc = ev.score;
    return sc != null && sc.length == 2 ? '${ev.team} ${sc[0]}–${sc[1]}' : ev.team;
  }

  /// four quick reactions on the goal row, then back to the room
  List<({String key, String emoji, bool mine})> get goalReactions => goalMoment == null ? const [] : reactionChoices(goalMoment!).take(4).toList();

  Future<void> reactToGoal(String key) async {
    final g = goalMoment;
    closeGoal();
    if (g != null && canReact) await react(g, key);
  }

  // ---- J8 search in this chat (the messages on the phone, plus a few older pages: texts are encrypted on the server) ----
  bool searching = false;
  final searchText = TextEditingController();
  List<ApiMessage> results = const [];
  int resultAt = 0;

  /// the list reads top-down from a point (a minute of the match, or a search result)
  bool get readingDown => travelMin != null || searchHit != null;

  ApiMessage? get searchHit => searching && results.isNotEmpty ? results[resultAt.clamp(0, results.length - 1)] : null;
  String get searchQuery => searchText.text.trim();

  void startSearch() {
    searching = true;
    travelMin = null;
    rebuildUi();
  }

  void stopSearch() {
    searching = false;
    searchText.clear();
    results = const [];
    rebuildUi();
  }

  /// what the search finds, oldest first; the newest one is shown first
  Future<void> search(String _) async {
    final q = searchQuery.toLowerCase();
    if (q.length < 2) {
      results = const [];
      rebuildUi();
      return;
    }
    // the phone's own search (its database): no server, no wait
    final found = await chat.searchMessages(q, room: roomId);
    if (searchQuery.toLowerCase() != q) return;   // (typed on meanwhile: a newer search answers)
    results = [for (final x in found.reversed) x.m];
    resultAt = results.isEmpty ? 0 : results.length - 1;
    await _showHit();
  }

  Future<void> _openOnResult(String q) async {
    searching = true;
    searchText.text = q;
    await search(q);
    final i = atMessage == null ? -1 : results.indexWhere((m) => m.id == atMessage);
    if (i >= 0 && i != resultAt) {
      resultAt = i;
      await _showHit();
    }
  }

  /// the result shown is in the conversation (older ones come from the phone first)
  Future<void> _showHit() async {
    final hit = searchHit;
    rebuildUi();
    if (hit == null) return;
    try {
      await chat.reachWithContext(roomId, hit.ts);   // (and what is stored just above it: read in its place)
    } on OcError {
      // (offline and not stored: the results still list it)
    }
    rebuildUi();
  }

  /// up: an older result; down: a newer one
  Future<void> searchOlder() async {
    if (resultAt > 0) resultAt--;
    await _showHit();
  }

  Future<void> searchNewer() async {
    if (resultAt < results.length - 1) resultAt++;
    await _showHit();
  }

  /// "2 of 3"
  String get searchCount => results.isEmpty ? (searchQuery.length < 2 ? '' : t('app.noResults')) : t('app.nOfM', {'n': resultAt + 1, 'm': results.length});

  // ---- J13 travel through the match: read the room from a minute ----
  /// null = live (the usual list)
  int? travelMin;

  OcMatchClock? get clock => OcMatchClock.of(room?.match, chat.messages(roomId));

  /// a match room that has started and has times to go by
  bool get canTravel => room?.isMatch == true && room!.match!.status != ApiMatchStatus.upcoming && clock != null;

  /// the last minute: now (live) or the end (at least 90)
  int get travelMax {
    final mt = room?.match, c = clock;
    if (mt == null || c == null) return 90;
    if (mt.status == ApiMatchStatus.live) return mt.minute ?? c.minuteAt(DateTime.now().millisecondsSinceEpoch);
    final last = chat.messages(roomId).where((m) => m.ev != null).fold<int>(0, (n, m) => m.ev!.min > n ? m.ev!.min : n);
    return last > 90 ? last : 90;
  }

  /// minutes with a goal (dots on the bar)
  List<int> get goalMinutes => [
    for (final m in chat.messages(roomId))
      if (m.ev != null && const {ApiMatchEventK.goal, ApiMatchEventK.own, ApiMatchEventK.pen}.contains(m.ev!.k)) m.ev!.min,
  ];

  /// start at the last goal (else ten minutes ago)
  void startTravel() {
    if (searching) stopSearch();
    final goals = goalMinutes;
    travelMin = goals.isNotEmpty ? goals.last : (travelMax - 10).clamp(0, travelMax);
    rebuildUi();
  }

  void travelTo(int minute) {
    travelMin = minute.clamp(0, travelMax);
    rebuildUi();
  }

  void backToLive() {
    travelMin = null;
    rebuildUi();
  }

  String get travelTitle => t('app.readingFrom', {'min': OcFormat.minute(travelMin ?? 0)});

  // ---- I8 mentions: "@" + letters before the cursor offers people of this room ----
  String? _mentionQuery;
  static final _mentionAt = RegExp(r'(?:^|\s)@([\p{L}\p{N}_]{0,20})$', unicode: true);

  /// shared rooms (in a one-to-one chat there is nobody else to name)
  bool get canMention => room != null && !room!.isPerson;

  void _onMention() {
    final sel = text.selection;
    final before = sel.isValid && sel.baseOffset <= text.text.length ? text.text.substring(0, sel.baseOffset) : text.text;
    final hit = canMention ? _mentionAt.firstMatch(before) : null;
    final q = hit?.group(1);
    if (q != _mentionQuery) {
      _mentionQuery = q;
      rebuildUi();
    }
  }

  /// up to 5 people for the query: who wrote here (newest first), then who is here now; names starting with it
  List<String> get mentionPeople {
    final q = _mentionQuery?.toLowerCase();
    if (q == null) return const [];
    final ids = <String>[];
    for (final m in chat.messages(roomId).reversed) {
      final by = m.by;
      if (by != null && by != chat.uid && !ids.contains(by)) ids.add(by);
    }
    for (final id in chat.hereIds(roomId)) {
      if (id != chat.uid && !ids.contains(id)) ids.add(id);
    }
    bool fits(String id) => q.isEmpty || chat.nameOf(id).toLowerCase().split(RegExp(r'\s+')).any((w) => w.startsWith(q));
    return ids.where(fits).take(5).toList();
  }

  /// put "@Name " in place of "@que"
  void pickMention(String id) {
    final sel = text.selection;
    final at = sel.isValid ? sel.baseOffset : text.text.length;
    final before = text.text.substring(0, at), after = text.text.substring(at);
    final hit = _mentionAt.firstMatch(before);
    if (hit == null) return;
    final start = before.lastIndexOf('@');
    final insert = '@${chat.nameOf(id)} ';
    text.value = TextEditingValue(
      text: before.substring(0, start) + insert + after,
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
    _mentionQuery = null;
    rebuildUi();
  }

  /// names shown in colour in this room's messages ("@Ana Test")
  List<String> get mentionNames {
    final names = <String>{chat.realName(chat.uid ?? '')};
    for (final m in chat.messages(roomId)) {
      if (m.by != null) names.add(chat.nameOf(m.by));
    }
    return names.where((n) => n.isNotEmpty && n != '…').toList();
  }

  void _onTyping() {
    final has = text.text.trim().isNotEmpty;
    if (has == _typingSent) return;
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 300), () {
      _typingSent = has;
      unawaited(_live.setRoom(roomId, typing: has));
    });
  }

  @override
  void dispose() {
    _goalSub?.cancel();
    _goalTimer?.cancel();
    _e2eeSub?.cancel();
    chat.removeListener(_onChange);
    _typing?.cancel();
    unawaited(_media.stopPlaying());
    _forget(draft);
    if (_media.recording) unawaited(_media.cancelRecording());
    holdOffset.dispose();
    _tick?.cancel();
    unawaited(_live.setRoom(null));
    text.dispose();
    searchText.dispose();
    focus.dispose();
    super.dispose();
  }

  // ---- header ----
  String get title => room?.title ?? '';

  OcRoomPicture get picture => room == null ? (name: '', gradient: null, photo: null, online: false) : chat.roomPicture(room!);

  /// typing… / online / last seen / members / who is here
  ({String text, bool accent}) get subtitle {
    final r = room;
    if (r == null) return (text: '', accent: false);
    final typers = chat.typers(roomId);
    if (typers.isNotEmpty) {
      if (r.isPerson) return (text: t('chat.typingShort'), accent: true);
      return (
        text: typers.length == 1 ? t('chat.isTyping', {'name': chat.nameOf(typers.first)}) : t('chat.peopleAreTyping', {'n': typers.length}),
        accent: true,
      );
    }
    if (r.pendingOut) return (text: t('pm.waitingShort'), accent: false);
    if (searching && results.isNotEmpty) return (text: results.length == 1 ? t('app.resultFor', {'q': searchQuery}) : t('app.resultsFor', {'n': results.length, 'q': searchQuery}), accent: false);
    if (shield) return (text: t('app.shieldOn'), accent: false);
    final g = r.group;
    if (g != null) {
      return (text: t(g.members == 1 ? 'groups.sub1' : 'groups.sub', {'kind': t('groups.kind.${g.kind.wire}'), 'n': OcFormat.count(g.members)}), accent: false);
    }
    if (r.isPerson) {
      if (chat.isOnline(r.uid)) return (text: t('chat.online'), accent: true);
      final seen = r.kind == OcRoomKind.support
          ? chat.agent?.lastSeen
          : r.kind == OcRoomKind.sup
          ? chat.threads[r.uid]?.lastSeen
          : chat.rels[r.uid]?.lastSeen;
      if (seen != null && seen > 0) return (text: lastSeen(seen), accent: false);
      return (text: r.kind == OcRoomKind.support ? t('chat.agentSub') : '', accent: false);
    }
    final here = chat.hereCount(roomId);
    if (r.isMatch) {
      return (
        text: here > 0 ? '${r.match!.league ?? t('chat.eventRoom')} · ${t('app.here', {'n': OcFormat.count(here)})}' : (r.match!.league ?? t('chat.eventRoom')),
        accent: false,
      );
    }
    return (text: here > 0 ? t('chat.onlineCount', {'n': here}) : t('chat.loungeSub'), accent: false);
  }

  String lastSeen(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms), now = DateTime.now();
    final day = OcFormat.day(d, now, today: t('time.todayLower'), yesterday: t('time.yesterdayLower'));
    return t('chat.lastSeen', {'day': day, 'time': OcFormat.time(d)});
  }

  String matchStatus(ApiMatch m) => chat.matchStatus(m);

  // ---- J3 spoiler shield ----
  /// rooms where people talk about matches (not private chats or help chats)
  bool get canShield => room != null && !room!.isPerson;
  bool get shield => canShield && chat.shielded(roomId);
  Future<void> toggleShield() => chat.setShield(roomId, !shield);
  bool hidden(ApiMessage m) => chat.hidden(roomId, m);
  void reveal(ApiMessage m) => chat.reveal(m.id);

  /// C12: the match's statistics, line-ups, timeline and odds
  void openStats() {
    final mt = room?.match;
    if (mt != null) _nav.navigateToMatchStatsView(matchId: mt.id, match: mt, fromRoom: true);
  }

  // ---- tapping a quote: to the message it answers ----
  /// the message being shown after a tap on its quote (lit for a moment), and a count the list watches to scroll
  String? flashId;
  int jumps = 0;

  /// Scroll to the message [msg] answers, loading older ones (phone first, then the server) until it is there.
  Future<void> openQuote(ApiMessage msg) async {
    final id = msg.reply?.id;
    if (id == null) return;
    bool here() => chat.messages(roomId).any((x) => x.id == id);
    try {
      for (var page = 0; !here() && page < 25; page++) {
        if (!await chat.loadOlder(roomId)) break;
      }
    } on OcError {
      // (offline: only what is on the phone)
    }
    if (!here()) {
      locator<ToastService>().show(t('chat.quoteGone'));
      return;
    }
    flashId = id;
    jumps++;
    rebuildUi();
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    if (flashId == id) {
      flashId = null;
      rebuildUi();
    }
  }

  // ---- the messages ----
  bool loadingOlder = false;

  List<OcItem> get items {
    // (people I hid in this room after reporting them: J4)
    var list = chat.messages(roomId).where((m) => !chat.hidesAuthor(roomId, m.by)).toList();
    // J13: reading back from a minute of the match
    final from = travelMin, clock = from == null ? null : this.clock;
    if (from != null && clock != null) list = list.where((m) => clock.minuteAt(m.ts) >= from).toList();
    // J8: from just above the search result on screen
    final hit = searchHit;
    if (hit != null) {
      final i = list.indexWhere((m) => m.id == hit.id);
      if (i >= 0) list = list.sublist(i > 2 ? i - 2 : 0);
    }
    final out = <OcItem>[];
    if (list.isNotEmpty && !readingDown) out.add(OcStartItem(loading: loadingOlder || chat.hasOlder(roomId)));
    if (!readingDown && _e2ee.sealedChat(roomId)) {
      out.add(OcNoteItem(t('e2ee.encrypted'), icon: Icons.lock_outline_rounded));
    }
    final now = DateTime.now();
    DateTime? day;
    var newShown = false;
    for (var i = 0; i < list.length; i++) {
      final m = list[i];
      final d = DateTime.fromMillisecondsSinceEpoch(m.ts);
      if (day == null || d.year != day.year || d.month != day.month || d.day != day.day) {
        day = d;
        out.add(OcDayItem(OcFormat.day(d, now, today: t('time.today'), yesterday: t('time.yesterday'))));
      }
      if (!newShown && !readingDown && _seenAtOpen > 0 && m.ts > _seenAtOpen && m.by != chat.uid && m.ev == null) {
        newShown = true;
        out.add(const OcNewItem());
      }
      if (m.ev != null) {
        out.add(OcEventItem(m));
        continue;
      }
      bool same(ApiMessage? o) => o != null && o.ev == null && o.by == m.by && (o.ts - m.ts).abs() < 5 * 60 * 1000 && _sameDay(o.ts, m.ts);
      out.add(OcMessageItem(m, first: !same(i > 0 ? list[i - 1] : null), last: !same(i + 1 < list.length ? list[i + 1] : null)));
    }
    final pm = OcRoomIds.pmUid(roomId);
    if (!readingDown && pm != null && _e2ee.codeChanged(pm)) {
      out.add(OcNoteItem(t('e2ee.codeChanged', {'name': chat.nameOf(pm)}), icon: Icons.shield_outlined));
    }
    return out;
  }

  static bool _sameDay(int a, int b) {
    final x = DateTime.fromMillisecondsSinceEpoch(a), y = DateTime.fromMillisecondsSinceEpoch(b);
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }

  bool get empty => chat.messages(roomId).isEmpty;

  /// the empty chat's words
  ({String title, String body}) get emptyText {
    final r = room;
    if (r?.kind == OcRoomKind.support) return (title: t('chat.emptyTitle'), body: t('chat.agentHint'));
    if (r?.kind == OcRoomKind.lounge) return (title: t('chat.emptyTitle'), body: t('chat.loungeHint'));
    if (r?.channel == true) {
      return (title: t('chat.channelEmptyTitle'), body: t(r!.group!.canPost ? 'chat.channelEmptyOwner' : 'chat.channelEmptyBody'));
    }
    return (title: t('chat.emptyTitle'), body: t('chat.emptyBody'));
  }

  String get newMessages => t('chat.newMessages');
  String get startText => t('chat.historyStart');

  Future<void> loadOlder() async {
    if (loadingOlder || !chat.hasOlder(roomId)) return;
    loadingOlder = true;
    rebuildUi();
    try {
      await chat.loadOlder(roomId);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    } finally {
      loadingOlder = false;
      rebuildUi();
    }
  }

  // ---- one message ----
  bool mine(ApiMessage m) => m.by != null && m.by == chat.uid;

  /// names in shared rooms (not in one-to-one chats, not mine)
  bool showAuthor(ApiMessage m) => !(room?.isPerson ?? false) && !mine(m);

  String author(ApiMessage m) => chat.nameOf(m.by);

  Color? authorColor(ApiMessage m) {
    final p = chat.profiles[m.by];
    return OcGradient.firstColor(p?.gradient) ?? _hex(p?.color);
  }

  static Color? _hex(String? h) => h == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(h) ? null : Color(int.parse('FF${h.substring(1)}', radix: 16));

  bool staffBadge(ApiMessage m) => chat.profiles[m.by]?.staff == true;

  String time(ApiMessage m) => OcFormat.timeMs(m.ts);

  /// my message's ticks (clock while sending)
  OcTick? tick(ApiMessage m) {
    if (!mine(m)) return null;
    if (chat.stateOf(m) == OcSendState.pending) return OcTick.pending;
    if (chat.stateOf(m) == OcSendState.failed) return null;
    return chat.tickOf(roomId, m);
  }

  bool failed(ApiMessage m) => chat.stateOf(m) == OcSendState.failed;

  List<OcReaction> reactions(ApiMessage m) => [
    for (final e in ChatService.reactionEmoji.entries)
      if ((m.reactions[e.key]?.length ?? 0) > 0)
        OcReaction(key: e.key, emoji: e.value, count: m.reactions[e.key]!.length, mine: m.reactions[e.key]![chat.uid] == true),
  ];

  String reactionLabel(OcReaction r) =>
      r.mine ? t('chat.reactionsAriaMine', {'n': r.count, 'name': t('react.${r.key}')}) : t('chat.reactionsAria', {'n': r.count, 'name': t('react.${r.key}')});

  String? quoteName(ApiMessage m) => m.reply == null ? null : chat.nameOf(m.reply!.by);

  /// an answer to a story: whose story it was ("Your story" / "Ana’s story") and what it was
  String storyQuoteName(ApiMessage m) =>
      m.by == chat.uid ? t('stories.theirStory', {'name': chat.nameOf(personId).split(' ').first}) : t('stories.yourStory');
  String storyQuoteText(ApiMessage m) => switch (m.story?.kind) {
        ApiMessageStoryKind.photo => t('stories.photo'),
        ApiMessageStoryKind.video => t('stories.video'),
        _ => t('stories.text'),
      };
  String quoteText(ApiMessage m) {
    final q = m.reply!;
    if (q.text.isNotEmpty) return q.text;
    return switch (q.kind) {
      ApiReplyRefKind.photo => t('chat.photo'),
      ApiReplyRefKind.voice => '${t('chat.voice')}${q.dur == null ? '' : ' · ${OcFormat.duration(q.dur!)}'}',
      _ => t('chat.quoteGone'),
    };
  }

  String eventTitle(ApiMatchEvent ev) => t(ev.off == true ? 'ev.off' : 'ev.${ev.k.wire}').toUpperCase();
  String eventDetail(ApiMatchEvent ev) {
    final who = ev.player != null ? '${ev.player}, ${ev.team}' : ev.team;
    final score = ev.score != null && ev.score!.length == 2 && ev.off != true ? ' · ${ev.score![0]}–${ev.score![1]}' : '';
    return '$who$score';
  }

  String eventKind(ApiMatchEvent ev) => switch (ev.k) {
    ApiMatchEventK.yellow => 'yellow',
    ApiMatchEventK.red || ApiMatchEventK.red2 => 'red',
    _ => 'goal',
  };

  String fileUrl(String url) => locator<ApiService>().fileUrl(url);

  /// a picture / voice message that can't be seen, and why
  String? lockedText(ApiMessage m) {
    final what = m.locked?.kind == ApiReplyRefKind.voice ? t('media.whatVoice') : t('media.whatPhoto');
    if (m.locked != null) {
      return switch (m.locked!.why) {
        ApiMessageLockedWhy.signin => t('media.lock.signin', {'what': what}),
        ApiMessageLockedWhy.group => t('media.lock.group', {'what': what}),
        ApiMessageLockedWhy.team => t('media.lock.team', {'what': what}),
        _ => t('media.lock.none'),
      };
    }
    if (m.expired == ApiReplyRefKind.photo) return t('media.photoExpired');
    if (m.expired == ApiReplyRefKind.voice) return t('media.voiceExpired');
    return null;
  }

  // ---- J11 photos load by themselves, or on a tap (on mobile data / never) ----
  final _data = locator<DataService>();
  final _loaded = <String>{};
  bool photoLoads(ApiMessage m) => _data.autoLoadPhotos || mine(m) || _loaded.contains(m.id);

  /// encrypted photos being downloaded, and the ones whose download failed (a tap tries again)
  final _fetchingPhoto = <String>{}, _failedPhoto = <String>{};
  bool photoBusy(ApiMessage m) => _fetchingPhoto.contains(m.id);

  /// the photo is on screen in full (not a preview waiting for a tap or a download)
  bool photoReady(ApiMessage m) => photoLoads(m) && !m.image!.url.startsWith('sealed:');

  /// The photo's address. An encrypted one not on the phone yet (`sealed:`) starts downloading here when photos load
  /// by themselves (or after a tap); it shows once it is decrypted.
  String photoUrl(ApiMessage m) {
    final u = m.image!.url;
    if (!u.startsWith('sealed:')) return fileUrl(u);
    if (photoLoads(m) && !_fetchingPhoto.contains(m.id) && !_failedPhoto.contains(m.id)) {
      _fetchingPhoto.add(m.id);
      unawaited(_openPhoto(m, u));
    }
    return u;
  }

  Future<void> _openPhoto(ApiMessage m, String sealed) async {
    String? at;
    try {
      at = await _e2ee.openSealed(sealed);
    } catch (_) {
      at = null;
    }
    _fetchingPhoto.remove(m.id);
    if (at == null) {
      _failedPhoto.add(m.id);
      if (_loaded.contains(m.id)) locator<ToastService>().show(t('media.err.download'), kind: OcToastKind.bad);
    }
    rebuildUi();
  }

  /// "↓ 1.2 MB" on a photo waiting for a tap or its download
  String photoPill(ApiMessage m) => m.image!.size == null ? t('app.data.tapToLoad') : OcFormat.size(m.image!.size!);

  /// a tap on a photo waiting: load it (again, after a failed download)
  void loadPhoto(ApiMessage m) {
    _loaded.add(m.id);
    _failedPhoto.remove(m.id);
    rebuildUi();
  }

  // ---- C5 voice messages: playing ----
  final _media = locator<MediaService>();
  bool isPlaying(ApiMessage m) => m.voice != null && m.voice!.url.isNotEmpty && _media.playing == fileUrl(m.voice!.url);

  /// this voice message is the one the player holds (playing, or paused where it stopped): its bubble shows the progress
  bool isLoaded(ApiMessage m) => m.voice != null && m.voice!.url.isNotEmpty && _media.current == fileUrl(m.voice!.url);
  Stream<Duration>? voicePosition(ApiMessage m) => isLoaded(m) ? _media.position : null;

  /// drag or tap on the waveform: go there ([fraction] 0–1)
  Future<void> seekVoice(ApiMessage m, double fraction) async {
    if (m.voice == null || m.voice!.url.isEmpty) return;
    try {
      await _media.seek(fileUrl(m.voice!.url), Duration(milliseconds: (m.voice!.dur * 1000 * fraction.clamp(0.0, 1.0)).round()));
    } catch (_) {
      _toast.show(t('app.voiceFailed'), kind: OcToastKind.bad);
    }
  }

  Future<void> playVoice(ApiMessage m) async {
    if (m.voice == null || m.voice!.url.isEmpty) return; // (still sending)
    try {
      await _media.toggle(fileUrl(m.voice!.url));
    } catch (_) {
      _toast.show(t('app.voiceFailed'), kind: OcToastKind.bad);
    }
  }

  // ---- C8 stickers in the chat: the tray in place of the keyboard ----
  bool stickersOpen = false;
  OcStickerTab stickerTab = OcStickerTab.team;
  List<ApiMySticker> myStickers = const [];
  bool _myStickersLoaded = false;

  /// stickers here: wherever I may write
  bool get canSticker => !chat.guest && chat.canPost && gate == null && editing == null;
  List<ApiTeamSticker> get teamStickers => _config.config?.stickers ?? const [];

  Future<void> toggleStickers() async {
    stickersOpen = !stickersOpen;
    if (stickersOpen) {
      focus.unfocus();
      if (chat.recentStickers.isNotEmpty && !_myStickersLoaded) stickerTab = OcStickerTab.recent;
      if (!_myStickersLoaded) {
        _myStickersLoaded = true;
        try {
          myStickers = await _media.myStickers();
        } on OcError {
          // (the team's stickers still show)
        }
      }
    } else {
      focus.requestFocus();
    }
    rebuildUi();
  }

  void pickStickerTab(OcStickerTab t) {
    stickerTab = t;
    rebuildUi();
  }

  /// counts what I send (any kind): the list scrolls down to it when I had scrolled up
  int sends = 0;

  Future<void> sendSticker(String url) async {
    final quote = replyTo;
    replyTo = null;
    sends++;
    rebuildUi();
    try {
      await chat.sendSticker(roomId, url, replyTo: quote);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('chat.sendFailed'), kind: OcToastKind.bad);
    }
  }

  // ---- C5 voice messages: recording ----
  /// voice messages may be sent here (the same rules as the server's)
  bool get canVoice {
    if (chat.guest || !chat.canPost || gate != null) return false;
    if (chat.canEdit || roomId == OcRoomIds.support || OcRoomIds.supUid(roomId) != null) return true;
    if (chat.groupOf(roomId)?.media.view == ApiRoomMediaView.none) return false;
    if (OcRoomIds.pmUid(roomId) != null) return _config.config?.chat.pmVoice == true;
    return chat.perms?.sendPictures == true;
  }

  bool get recording => _media.recording;

  /// "0:07"
  String get recordTime => OcFormat.duration(_media.recordedSeconds);
  List<double> get recordLevels => _media.levels;

  Future<void> startRecording() async {
    if (!await locator<PermissionFlow>().ensure(OcPermission.microphone)) return;
    try {
      await _media.startRecording();
    } catch (_) {
      _toast.show(t('app.recordFailed'), kind: OcToastKind.bad);
    }
  }

  Future<void> cancelRecording() => _media.cancelRecording();

  // ---- holding the microphone: let go to send, slide left to throw away, slide up to lock ----
  /// the microphone is held (the recording shows in the hold bar, the finger still on the button)
  bool holding = false;

  /// where the finger is from where it began
  final holdOffset = ValueNotifier<Offset>(Offset.zero);

  /// the finger is down: set at once, cleared when it lifts (the permission and the recorder take a moment)
  bool _holdLive = false;
  OcMicRelease? _released;

  Future<void> holdStart() async {
    _holdLive = true;
    _released = null;
    if (!await locator<PermissionFlow>().ensure(OcPermission.microphone)) {
      _holdLive = false;
      return;
    }
    // (let go while the permission was asked: nothing was recorded)
    if (!_holdLive) return;
    holding = true;
    holdOffset.value = Offset.zero;
    unawaited(HapticFeedback.selectionClick());
    rebuildUi();
    try {
      await _media.startRecording();
    } catch (_) {
      holding = false;
      _toast.show(t('app.recordFailed'), kind: OcToastKind.bad);
      rebuildUi();
      return;
    }
    // (let go before the recorder had started: finish as the finger did)
    if (!_holdLive && _released != null) await holdRelease(_released!);
  }

  void holdMove(Offset o) => holdOffset.value = o;

  Future<void> holdRelease(OcMicRelease how) async {
    _released = how;
    _holdLive = false;
    if (!holding || !_media.recording) return; // (the recorder is still starting: holdStart finishes it)
    holding = false;
    holdOffset.value = Offset.zero;
    switch (how) {
      case OcMicRelease.cancel:
        await _media.cancelRecording();
      case OcMicRelease.lock:
        // (the same recording goes on, now with its own bar: delete, listen, send)
        unawaited(HapticFeedback.mediumImpact());
      case OcMicRelease.send:
        await sendRecording();
    }
    rebuildUi();
  }

  // ---- a recording to listen to before it is sent ----
  OcRecording? draft;
  String? get draftUrl => draft?.path == null ? null : Uri.file(draft!.path!).toString();
  bool get draftPlaying => draftUrl != null && _media.playing == draftUrl;
  Stream<Duration>? get draftPosition => draftUrl != null && _media.current == draftUrl ? _media.position : null;

  Future<void> reviewRecording() async {
    final r = await _media.stopForReview();
    if (r == null) {
      _toast.show(t('app.recordShort'));
      return;
    }
    draft = r;
    rebuildUi();
  }

  Future<void> toggleDraft() async {
    final url = draftUrl;
    if (url == null) return;
    try {
      await _media.toggle(url);
    } catch (_) {
      _toast.show(t('app.voiceFailed'), kind: OcToastKind.bad);
    }
  }

  Future<void> seekDraft(double fraction) async {
    final url = draftUrl, d = draft;
    if (url == null || d == null) return;
    try {
      await _media.seek(url, Duration(milliseconds: (d.seconds * 1000 * fraction.clamp(0.0, 1.0)).round()));
    } catch (_) {
      _toast.show(t('app.voiceFailed'), kind: OcToastKind.bad);
    }
  }

  Future<void> discardDraft() async {
    final d = draft;
    draft = null;
    await _media.stopPlaying();
    _forget(d);
    rebuildUi();
  }

  Future<void> sendDraft() async {
    final d = draft;
    if (d == null) return;
    draft = null;
    await _media.stopPlaying();
    await _sendVoice(d);
    _forget(d);
  }

  /// the file of a kept recording is no longer needed
  void _forget(OcRecording? d) {
    final path = d?.path;
    if (path != null) unawaited(File(path).delete().catchError((Object _) => File(path)));
  }

  Future<void> sendRecording() async {
    final r = await _media.stopRecording();
    if (r == null) {
      _toast.show(t('app.recordShort'));
      return;
    }
    await _sendVoice(r);
  }

  Future<void> _sendVoice(OcRecording r) async {
    final quote = replyTo;
    replyTo = null;
    sends++;
    rebuildUi();
    try {
      await chat.sendVoice(roomId, r, replyTo: quote);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('chat.sendFailed'), kind: OcToastKind.bad);
    }
  }

  Future<void> openPicture(ApiMessage m) => _nav.navigateToPictureViewerView(
    url: fileUrl(m.image!.url),
    thumb: m.image!.thumb,
    title: mine(m) ? t('chat.you') : author(m),
    subtitle: time(m),
    caption: m.text,
    heroTag: m.id,
    saveLabel: m.nosave == true || m.image!.url.isEmpty ? null : t('app.saveToPhone'),
    savedLabel: t('app.savedToPhone'),
    saveFailedLabel: t('app.saveFailed'),
  );

  // ---- composer ----
  ApiMessage? replyTo;

  void reply(ApiMessage m) {
    if (editing != null) cancelReply();
    replyTo = m;
    rebuildUi();
    focus.requestFocus();
  }

  void cancelReply() {
    if (editing != null) text.clear();
    replyTo = null;
    editing = null;
    rebuildUi();
  }

  /// the bar over the composer: replying to someone, or changing my message
  bool get hasBar => replyTo != null || editing != null;
  String get replyTitle => editing != null
      ? t('app.editing')
      : replyTo == null
      ? ''
      : t('chat.replyingTo', {'name': mine(replyTo!) ? t('chat.you') : author(replyTo!)});
  String get replyLine => editing != null
      ? chat.messagePreview(editing!)
      : replyTo == null
      ? ''
      : chat.messagePreview(replyTo!);

  // ---- edit my message (the composer takes its text; Send saves) ----
  ApiMessage? editing;

  void startEdit(ApiMessage m) {
    editing = m;
    replyTo = null;
    text.text = m.text;
    text.selection = TextSelection.collapsed(offset: m.text.length);
    rebuildUi();
    focus.requestFocus();
  }

  /// "edited 20:09" under a changed message
  String timeLabel(ApiMessage m) => m.edited == null ? time(m) : '${t('app.edited')} ${time(m)}';

  /// the team answers in the partner's name
  String get hint => room?.kind == OcRoomKind.sup ? t('app.replyAs', {'name': _config.config?.agentName ?? t('chat.agentDefault')}) : t('chat.placeholder');

  /// open reports on a message (the team)
  int reportsOf(ApiMessage m) => chat.canEdit ? (chat.reports[m.id] ?? 0) : 0;

  int get maxLength => chat.maxLength;
  int get slowLeft => chat.slowLeft(roomId);

  /// pictures allowed here (C6 comes with the photo picker)
  bool get canAttach {
    if (chat.guest || !chat.canPost) return false;
    if (chat.canEdit || roomId == OcRoomIds.support) return true;
    final g = chat.groupOf(roomId);
    if (g?.media.view == ApiRoomMediaView.none) return false;
    if (OcRoomIds.pmUid(roomId) != null) return _config.config?.chat.pmPictures == true;
    return chat.perms?.sendPictures == true;
  }

  /// C6 + : a photo from the library or the camera; the text in the box goes with it as its caption
  /// a video (squeezed first) or a document: picked, then queued like a photo
  Future<void> _attachFile({required bool video, bool camera = false}) async {
    final caption = text.text.trim(), quote = replyTo;
    // (recording needs the camera and the microphone; the library needs nothing)
    if (camera && !(await locator<PermissionFlow>().ensure(OcPermission.camera) && await locator<PermissionFlow>().ensure(OcPermission.microphone))) return;
    try {
      if (video) {
        final v = await _media.pickVideo(camera: camera);
        if (v == null) return;
        text.clear();
        replyTo = null;
        sends++;
        rebuildUi();
        await chat.sendVideo(roomId, v, caption: caption, replyTo: quote);
      } else {
        final d = await _media.pickDocument();
        if (d == null) return;
        text.clear();
        replyTo = null;
        sends++;
        rebuildUi();
        await chat.sendDocument(roomId, d, caption: caption, replyTo: quote);
      }
    } on OcMediaLimit catch (e) {
      _toast.show(t(e.key, e.args), kind: OcToastKind.bad);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('chat.sendFailed'), kind: OcToastKind.bad);
    } catch (_) {
      _toast.show(t('app.pickFailed'), kind: OcToastKind.bad);
    }
  }

  // ---- opening a video or a document: it is brought to the phone (checked), then shown ----
  final _opening = <String>{};
  bool isOpening(ApiMessage m) => _opening.contains(m.id);

  /// a copy of the file in the phone's temporary folder under its real name (the viewers need the extension); null
  /// when it can't be had
  Future<String?> _localCopy(ApiMessage m, String url, String name, String? sha) async {
    var u = url;
    if (u.startsWith('sealed:')) {
      u = await locator<E2eeService>().openSealed(u) ?? '';
      if (u.isEmpty) return null;
    }
    final dir = Directory('${(await getTemporaryDirectory()).path}/oc-open');
    await dir.create(recursive: true);
    final safe = '${m.id}-$name'.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final out = File('${dir.path}/$safe');
    if (out.existsSync()) return out.path;
    if (u.startsWith('file:')) {
      await File.fromUri(Uri.parse(u)).copy(out.path);
    } else {
      final data = await locator<ApiService>().download(fileUrl(u));
      if (sha != null && sha.isNotEmpty && OcFileCrypto.sha256Hex(data) != sha) throw const FormatException('checksum');
      await out.writeAsBytes(data, flush: true);
    }
    return out.path;
  }

  Future<void> openVideo(ApiMessage m) async {
    final v = m.video;
    if (v == null || v.url.isEmpty || !_opening.add(m.id)) return; // (still sending, or already opening)
    rebuildUi();
    try {
      final path = await _localCopy(m, v.url, 'video.mp4', v.sha256);
      if (path == null) throw const FormatException('not here');
      await _nav.navigateToVideoPlayerView(
        path: path,
        title: mine(m) ? t('chat.you') : author(m),
        subtitle: time(m),
        saveLabel: m.nosave == true ? null : t('app.saveToPhone'),
        savedLabel: t('app.savedToPhone'),
        saveFailedLabel: t('app.saveFailed'),
      );
    } catch (_) {
      _toast.show(t('app.fileFailed'), kind: OcToastKind.bad);
    } finally {
      _opening.remove(m.id);
      rebuildUi();
    }
  }

  Future<void> openDocument(ApiMessage m) async {
    final d = m.doc;
    if (d == null || d.url.isEmpty || !_opening.add(m.id)) return;
    rebuildUi();
    try {
      final path = await _localCopy(m, d.url, d.name, d.sha256);
      if (path == null) throw const FormatException('not here');
      final r = await OpenFile.open(path);
      if (r.type != ResultType.done) _toast.show(t('app.fileNoViewer'), kind: OcToastKind.bad);
    } catch (_) {
      _toast.show(t('app.fileFailed'), kind: OcToastKind.bad);
    } finally {
      _opening.remove(m.id);
      rebuildUi();
    }
  }

  Future<void> attach() async {
    final pick = await locator<MenuService>().show(
      align: OcMenuAlign.start,
      closeLabel: t('md.close'),
      grid: true,
      actions: [
        OcMenuAction(id: 'library', label: t('app.photoLibrary'), icon: Icons.photo_library_outlined),
        OcMenuAction(id: 'camera', label: t('app.camera'), icon: Icons.photo_camera_outlined),
        OcMenuAction(id: 'recordVideo', label: t('app.recordVideo'), icon: Icons.video_camera_back_outlined),
        OcMenuAction(id: 'video', label: t('chat.video'), icon: Icons.videocam_outlined),
        OcMenuAction(id: 'document', label: t('chat.document'), icon: Icons.description_outlined),
      ],
    );
    if (pick == null) return;
    if (pick == 'video' || pick == 'document' || pick == 'recordVideo') return _attachFile(video: pick != 'document', camera: pick == 'recordVideo');
    final camera = pick == 'camera';
    // (the library picker of iOS 14+ and Android needs no permission; the camera does)
    if (camera && !await locator<PermissionFlow>().ensure(OcPermission.camera)) return;
    final List<OcPickedPhoto> photos;
    try {
      photos = camera ? [?await _media.pickPhoto(camera: true)] : await _media.pickPhotos();
    } catch (_) {
      _toast.show(t('app.photoFailed'), kind: OcToastKind.bad);
      return;
    }
    if (photos.isEmpty) return;
    final caption = text.text.trim(), quote = replyTo;
    try {
      if (photos.length > 1) {
        // C6 several: an album, straight away
        text.clear();
        replyTo = null;
        sends++;
        rebuildUi();
        await chat.sendAlbum(roomId, photos, caption: caption);
        return;
      }
      // C7 one: the editor first (crop, text, stickers, drawing, the caption)
      final r = await _nav.navigateToPhotoEditorView(photo: photos.single, caption: caption);
      if (r is! OcEditedPhoto) return;
      text.clear();
      replyTo = null;
      sends++;
      rebuildUi();
      await chat.sendPhoto(roomId, r.photo, caption: r.caption, replyTo: quote);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('chat.sendFailed'), kind: OcToastKind.bad);
    }
  }

  Future<void> send() async {
    final value = text.text;
    if (editing != null) return _saveEdit(value.trim());
    final problem = chat.problem(roomId, value.trim());
    if (problem != null) {
      _toast.show(problem, kind: OcToastKind.bad);
      return;
    }
    final quote = replyTo;
    text.clear();
    replyTo = null;
    sends++;
    rebuildUi();
    try {
      await chat.send(roomId, value, replyTo: quote);
    } on OcError catch (e) {
      _toast.show(e.offline ? t('chat.sendFailed') : (e.message ?? t('chat.sendFailed')), kind: OcToastKind.bad);
    }
  }

  /// "Didn't send": the menu next to the message offers these (no sheet)
  List<OcMenuAction> get failedActions => [
    OcMenuAction(id: 'retry', label: t('mp.retry'), icon: Icons.refresh_rounded),
    OcMenuAction(id: 'discard', label: t('app.discard'), icon: Icons.delete_outline_rounded, danger: true),
  ];

  Future<void> retry(ApiMessage m, String? picked) async {
    if (picked == 'discard') return chat.discard(m);
    if (picked != 'retry') return;
    try {
      await chat.retry(m);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('chat.sendFailed'), kind: OcToastKind.bad);
    }
  }

  // ---- C2 message menu ----
  /// reacting: whoever may write, and also members of channels / a team-only lounge (they can't write but react)
  bool get canReact => chat.canEdit || const {null, OcGate.channel, OcGate.teamOnly}.contains(chat.gate(roomId));

  List<({String key, String emoji, bool mine})> reactionChoices(ApiMessage m) => [
    for (final e in ChatService.reactions.entries) (key: e.key, emoji: e.value, mine: m.reactions[e.key]?[chat.uid] == true),
  ];

  Future<void> _saveEdit(String value) async {
    final m = editing!;
    if (value.isEmpty && m.image == null) return;
    final problem = value.isEmpty ? null : chat.problem(roomId, value);
    if (problem != null) {
      _toast.show(problem, kind: OcToastKind.bad);
      return;
    }
    try {
      await chat.edit(m, value);
      editing = null;
      text.clear();
      rebuildUi();
    } on OcError catch (e) {
      _toast.show(e.message ?? t('chat.sendFailed'), kind: OcToastKind.bad);
    }
  }

  /// what can be done with [m] here
  List<OcMenuAction> actions(ApiMessage m) {
    final g = chat.groupOf(roomId);
    final pending = chat.stateOf(m) != null || m.id.startsWith('local-');
    if (pending) return const [];
    // a call line: only removed from this phone (nothing to reply to, copy or forward)
    if (m.call != null) return [OcMenuAction(id: 'hide', label: t('chat.deleteForMe'), icon: Icons.delete_sweep_outlined, danger: true)];
    final hasText = m.text.isNotEmpty;
    final copyOff = g?.media.save == false && m.text.isEmpty;
    final forwardOk =
        !chat.guest &&
        (chat.canEdit || (g == null ? (OcRoomIds.pmUid(roomId) == null || _config.config?.chat.pmForward == true) : g.forward)) &&
        m.locked == null &&
        m.expired == null;
    return [
      if (chat.gate(roomId) == null) OcMenuAction(id: 'reply', label: t('chat.reply'), icon: Icons.reply_rounded),
      if (chat.canChange(m) && chat.gate(roomId) == null) OcMenuAction(id: 'edit', label: t('app.edit'), icon: Icons.edit_outlined),
      if (forwardOk) OcMenuAction(id: 'forward', label: t('app.forward'), icon: Icons.shortcut_rounded),
      if (hasText && !copyOff) OcMenuAction(id: 'copy', label: t('chat.copy'), icon: Icons.copy_rounded),
      if (!chat.guest && chat.canSave(m))
        chat.isSaved(m.id)
            ? OcMenuAction(id: 'unsave', label: t('app.unsave'), icon: Icons.bookmark_rounded)
            : OcMenuAction(id: 'save', label: t('app.save'), icon: Icons.bookmark_border_rounded),
      if (mine(m) && g != null) OcMenuAction(id: 'info', label: t('app.info'), icon: Icons.info_outline_rounded),
      if (!mine(m) && !chat.guest && m.by != null && !chat.canEdit)
        chat.myReports.contains(m.id)
            ? OcMenuAction(id: 'reported', label: t('chat.reported'), icon: Icons.flag_rounded)
            : OcMenuAction(id: 'report', label: t('chat.report'), icon: Icons.flag_outlined, danger: true),
      // H2: the team mutes a member everywhere; group admins remove someone from the group
      if (chat.canEdit && m.by != null && !mine(m) && chat.profiles[m.by]?.staff != true)
        chat.isMuted(m.by)
            ? OcMenuAction(id: 'unmute', label: t('chat.unmute', {'name': author(m)}), icon: Icons.volume_up_outlined)
            : OcMenuAction(id: 'mute', label: t('chat.mute', {'name': author(m)}), icon: Icons.volume_off_outlined, danger: true),
      if (g != null && (g.isAdmin || chat.canEdit) && m.by != null && !mine(m) && chat.profiles[m.by]?.staff != true)
        OcMenuAction(id: 'kick', label: t('app.removeFromRoom'), icon: Icons.person_remove_outlined, danger: true),
      // delete for me: this phone only, at once; for everyone: mine (or the team), once the server confirms
      if (!chat.guest && !m.id.startsWith('local-')) OcMenuAction(id: 'hide', label: t('chat.deleteForMe'), icon: Icons.delete_sweep_outlined, danger: true),
      if (mine(m) || chat.canEdit) OcMenuAction(id: 'delete', label: t('chat.delete'), icon: Icons.delete_outline_rounded, danger: true),
    ];
  }

  Future<void> act(ApiMessage m, String action) async {
    switch (action) {
      case 'reply':
        reply(m);
      case 'edit':
        startEdit(m);
      case 'save':
      case 'unsave':
        await chat.setSaved(roomId, m, action == 'save');
        if (action == 'save') _toast.show(t('app.savedToast'), kind: OcToastKind.ok);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.text));
        _toast.show(t('chat.copied'), kind: OcToastKind.ok);
      case 'forward':
        await _nav.navigateToForwardView(message: m);
      case 'info':
        await _nav.navigateToMessageInfoView(roomId: roomId, messageId: m.id);
      case 'report':
        await _nav.navigateToReportView(roomId: roomId, messageId: m.id);
      case 'reported':
        _toast.show(t('chat.alreadyReported'));
      case 'mute':
        await _guard(() => chat.muteMember(m.by!, true), done: t('chat.mutedUser', {'name': author(m)}));
      case 'unmute':
        await _guard(() => chat.muteMember(m.by!, false), done: t('chat.unmutedUser', {'name': author(m)}));
      case 'kick':
        final g = chat.groupOf(roomId)!;
        final sure = await _dialogs.showCustomDialog(
          variant: DialogType.confirm,
          title: t('rooms.removeConfirm', {'name': author(m)}),
          mainButtonTitle: t('rooms.remove'),
          secondaryButtonTitle: t('search.cancel'),
          data: true,
        );
        if (sure?.confirmed == true) {
          await _guard(() => locator<RoomService>().member(g.id, m.by!, ApiRoomMemberInputAction.remove), done: t('app.removedFromRoom', {'name': author(m)}));
        }
      case 'delete':
        final ok = await _dialogs.showCustomDialog(
          variant: DialogType.confirm,
          title: t('app.deleteConfirm'),
          mainButtonTitle: t('chat.delete'),
          secondaryButtonTitle: t('search.cancel'),
          data: true,
        );
        if (ok?.confirmed == true) {
          try {
            await chat.remove(m);
            _toast.show(t('chat.deleted'), kind: OcToastKind.ok);
          } on OcError catch (e) {
            // (everyone sees a delete: without the server's yes it doesn't happen)
            _toast.show(e.offline || e.message == null ? t('chat.deleteFailed') : e.message!, kind: OcToastKind.bad);
          }
        }
      case 'hide':
        final ok = await _dialogs.showCustomDialog(
          variant: DialogType.confirm,
          title: t('chat.deleteForMeConfirm'),
          mainButtonTitle: t('chat.deleteForMe'),
          secondaryButtonTitle: t('search.cancel'),
          data: true,
        );
        if (ok?.confirmed == true) await _guard(() => chat.hideForMe(m), done: t('chat.deletedForMe'));
      default:
        if (ChatService.reactionEmoji.containsKey(action)) await react(m, action);
    }
  }

  Future<void> react(ApiMessage m, String key) async {
    if (!canReact) return;
    try {
      await chat.react(m, key);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('chat.reactionFailed'), kind: OcToastKind.bad);
    }
  }

  Future<void> _guard(Future<void> Function() work, {String? done}) async {
    try {
      await work();
      if (done != null) _toast.show(done, kind: OcToastKind.ok);
    } on OcError catch (e) {
      _toast.show(e.message ?? t('auth.err.generic'), kind: OcToastKind.bad);
    }
  }

  // ---- C13 gates ----
  OcGate? get gate => chat.gate(roomId);

  /// the gate's words and buttons
  ({IconData icon, String text, String? action, String? second}) get gateView {
    final name = room?.title ?? '';
    return switch (gate!) {
      OcGate.signIn => (icon: Icons.login_rounded, text: t('chat.gate.signIn'), action: t('chat.signIn'), second: null),
      OcGate.muted => (icon: Icons.volume_off_outlined, text: t('chat.gate.muted'), action: null, second: null),
      OcGate.readOnly => (icon: Icons.visibility_outlined, text: t('chat.gate.readOnly'), action: null, second: null),
      OcGate.teamOnly => (icon: Icons.campaign_outlined, text: t('chat.gate.loungeTeam'), action: null, second: null),
      OcGate.channel => (
        icon: Icons.campaign_outlined,
        text: room?.group?.owned == true ? t('groups.gate.channelOwned') : t('groups.gate.channel'),
        action: null,
        second: null,
      ),
      OcGate.join => (icon: Icons.group_add_outlined, text: t('groups.gate.open', {'name': name}), action: t('groups.join'), second: null),
      OcGate.ask => (icon: Icons.group_add_outlined, text: t('groups.gate.request', {'name': name}), action: t('groups.requestJoin'), second: null),
      OcGate.requested => (icon: Icons.schedule_rounded, text: t('groups.gate.requested'), action: null, second: t('groups.cancelRequest')),
      OcGate.invited => (
        icon: Icons.mail_outline_rounded,
        text: t('groups.gate.invited', {'name': name}),
        action: t('groups.join'),
        second: t('groups.decline'),
      ),
      OcGate.answer => (icon: Icons.list_alt_rounded, text: t('groups.gate.answer', {'name': name}), action: t('groups.answer'), second: null),
      OcGate.waiting => (icon: Icons.schedule_rounded, text: t('pm.waiting', {'name': name}), action: null, second: t('pm.cancel')),
      OcGate.blocked => (icon: Icons.block_rounded, text: t('pm.blockedGate'), action: null, second: null),
      OcGate.closed => (icon: Icons.block_rounded, text: t('pm.closedHint', {'name': name}), action: null, second: null),
    };
  }

  Future<void> gateAction({bool second = false}) async {
    final g = room?.group;
    switch (gate) {
      case OcGate.signIn:
        await _nav.navigateToSignInView();
      case OcGate.join:
      case OcGate.ask:
        if (g!.questions.isNotEmpty) {
          await _nav.navigateToJoinQuestionsView(groupId: g.id);
          return;
        }
        await runBusyFuture(_guard(() => chat.join(g.id), done: gate == OcGate.join ? t('groups.joined', {'name': title}) : t('groups.requested')));
      case OcGate.invited:
        if (second) {
          await runBusyFuture(_guard(() => chat.leave(g!.id)));
          _nav.back();
        } else {
          await runBusyFuture(_guard(() => chat.join(g!.id), done: t('groups.joined', {'name': title})));
        }
      case OcGate.requested:
        await runBusyFuture(_guard(() => chat.leave(g!.id)));
      case OcGate.waiting:
        await runBusyFuture(_guard(() => chat.respond(OcRoomIds.pmUid(roomId)!, ApiChatRespondInputAction.cancel)));
        _nav.back();
      case OcGate.answer:
        await _nav.navigateToJoinQuestionsView(groupId: g!.id, edit: true);
      default:
        return;
    }
  }

  void back() => _nav.back();

  /// the person behind this one-to-one chat (header tap → D1); null in shared rooms and the help chat
  String? get personId => room != null && (room!.kind == OcRoomKind.pm || room!.kind == OcRoomKind.sup) ? room!.uid : null;

  /// a private chat with a member: voice and video calls from the header (the server checks we're contacts)
  bool get canCall => OcFeatures.calls && room?.kind == OcRoomKind.pm && room?.uid != null;
  void voiceCall() => locator<CallService>().start(room!.uid!);
  void videoCall() => locator<CallService>().start(room!.uid!, video: true);

  // ---- a call as a line in this chat ("Voice call · 3:12", "Missed video call") ----
  bool callVideo(ApiMessage m) => m.call?.kind == ApiMessageCallKind.video;

  /// I called (the line is written by the caller)
  bool callOut(ApiMessage m) => mine(m);

  /// a call that rang here and nobody answered (said in red, with a call back)
  bool callMissed(ApiMessage m) {
    final s = m.call?.status;
    return !callOut(m) && (s == ApiMessageCallStatus.missed || s == ApiMessageCallStatus.cancelled || s == ApiMessageCallStatus.busy);
  }

  String callTitle(ApiMessage m) => callMissed(m)
      ? t(callVideo(m) ? 'calls.push.missedVideo' : 'calls.push.missedVoice')
      : t(callVideo(m) ? 'calls.videoCall' : 'calls.voiceCall');

  /// how long it lasted, or how it ended
  String callDetail(ApiMessage m) {
    final c = m.call!, out = callOut(m);
    return switch (c.status) {
      ApiMessageCallStatus.ended when (c.duration ?? 0) > 0 => OcFormat.duration(c.duration!),
      _ when callMissed(m) => canCall ? t('calls.tapToCallBack') : t('calls.missed'),
      ApiMessageCallStatus.missed => t('calls.noAnswer'),
      ApiMessageCallStatus.cancelled => t('calls.cancelled'),
      ApiMessageCallStatus.busy => t('calls.busy'),
      ApiMessageCallStatus.declined => out ? t('calls.declined') : t('calls.youDeclined'),
      ApiMessageCallStatus.failed => t('calls.failed'),
      _ => out ? t('calls.outgoing') : t('calls.incoming'),
    };
  }

  /// tap on the line: call back, the same kind of call
  void callBack(ApiMessage m) {
    if (canCall) unawaited(locator<CallService>().start(room!.uid!, video: callVideo(m)));
  }

  /// Whether a message's author can be opened from here. A group that keeps its members apart (`contact` off, the
  /// default) lets members open only the team and themselves; its admins open everyone.
  bool canOpenAuthor(String? uid) {
    if (uid == null) return false;
    final g = room?.group;
    if (g == null || g.contact == true || g.isAdmin || chat.canEdit || uid == chat.uid) return true;
    return chat.profiles[uid]?.staff == true;
  }

  Future<void> openPerson(String? uid) async {
    if (uid != null) await _nav.navigateToPersonView(uid: uid);
  }

  /// header tap: the person (one-to-one) or the group's info
  bool get headerOpens => personId != null || room?.group != null;
  Future<void> openHeader() async {
    if (personId != null) return openPerson(personId);
    final g = room?.group;
    if (g != null) await _nav.navigateToGroupInfoView(groupId: g.id);
  }
}
