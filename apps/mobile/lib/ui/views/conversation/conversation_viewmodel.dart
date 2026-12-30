import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_file/open_file.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/gif.dart';
import '../../../models/chat_room.dart';
import '../../../models/oc_error.dart';
import '../../../models/place.dart';
import '../../../models/poll.dart';
import '../../../models/translation.dart';
import '../../../models/voice_text.dart';
import '../../../services/theme_service.dart';
import '../../../services/transfer_service.dart';
import '../../../services/translate_service.dart';
import '../../../services/voice_text_service.dart';
import '../../../services/wallpaper_service.dart';
import '../../common/theme/oc_chat_look.dart';
import '../../../services/gif_service.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api/oc_watch.dart';
import '../../../services/api_service.dart';
import '../../../constants/oc_features.dart';
import '../../../services/call_service.dart';
import '../../../services/group_call_service.dart';
import '../../../services/chat_service.dart';
import '../../../services/match_service.dart';
import '../../../services/place_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/data_service.dart';
import '../../../services/media_service.dart';
import '../../../services/config_service.dart';
import '../../../services/e2ee/oc_sealed.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/expiry_service.dart';
import '../../../services/live_service.dart';
import '../../../services/room_service.dart';
import '../../../utils/text_edit.dart';
import '../../../utils/format.dart';
import '../../../utils/match_clock.dart';
import '../../../utils/gradient.dart';
import '../../../utils/links.dart';
import '../../widgets/common/oc_composer.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../widgets/common/oc_poll_card.dart';
import '../../widgets/common/oc_prediction_card.dart';
import '../../widgets/common/oc_sticker.dart';
import '../photo_editor/photo_editor_viewmodel.dart';
import '../poll_new/poll_new_view.dart';
import '../../common/oc_form_model.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_media_source.dart';
import '../../common/oc_media_spots.dart';
import '../../widgets/common/oc_message_parts.dart';
import '../../widgets/common/oc_moving.dart';
import 'conversation_gallery.dart';
import 'conversation_items.dart';

/// How a message looks when it is answered (OcReplyQuote).
class OcQuoteLook {
  const OcQuoteLook({required this.text, this.icon, this.image, this.thumb});
  final String text;
  final IconData? icon;
  final ImageProvider? image;
  final String? thumb;
}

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

  final text = TextEditingController();
  final focus = FocusNode();
  Timer? _typing, _tick;
  StreamSubscription<void>? _e2eeSub;
  bool _typingSent = false;

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _config, _media, _data, _groupCalls, _voice, _translate, _walls, _theme];
  final _groupCalls = locator<GroupCallService>();
  final _voice = locator<VoiceTextService>();
  final _translate = locator<TranslateService>();
  final _walls = locator<WallpaperService>();
  final _theme = locator<ThemeService>();

  /// how this chat looks: its theme, bubbles, font and what is behind it
  OcChatLook get look => _walls.look(roomId);
  ImageProvider? get wallPicture => _walls.picture(look.paper);

  /// the room as the list knows it; null when it's gone (left, closed)
  OcRoom? get room => chat.rooms.where((r) => r.id == roomId).firstOrNull;

  /// unread when the chat was opened: where "New messages" goes
  int _seenAtOpen = 0;
  int _countAtOpen = 0;

  // ---- open / close ----
  bool _opened = false;
  Future<void> open() async {
    if (searchFor case final q? when q.trim().length >= 2) unawaited(_openOnResult(q));
    // opened from the person's page (Search): the search bar, empty, ready for words
    if (searchFor case final q? when q.trim().isEmpty) startSearch();
    final list = chat.messages(roomId);
    _countAtOpen = chat.unread(roomId);
    // (just before the first unread one; nothing before it: no line)
    final theirs = [for (final m in list) if (m.by != chat.uid && m.ev == null && m.note == null) m];
    _seenAtOpen = _countAtOpen > 0 && list.length > _countAtOpen ? theirs[theirs.length - _countAtOpen].ts - 1 : 0;
    // the team opens a member's help chat: load it the first time
    final member = OcRoomIds.supUid(roomId);
    if (member != null) {
      try {
        await chat.loadThread(member);
      } on OcError catch (e) {
        say(e.message ?? t('auth.err.generic'));
      }
    }
    chat.addListener(_onChange);
    _live.addListener(_onChange);
    _e2eeSub = _e2ee.opened.listen((_) => rebuildUi());
    if (OcRoomIds.pmUid(roomId) case final pm?) unawaited(_e2ee.check(pm));
    unawaited(loadPoll());
    _data.watch();
    // what I wrote here and didn't send
    if (gate == null && text.text.isEmpty) _putDraft();
    _opened = true;
    focus.addListener(_onFocus);
    text.addListener(_onDraft);
    text.addListener(_onLink);
    text.addListener(_onTyping);
    unawaited(chat.loadPinned(roomId));
    unawaited(_voice.ready());
    unawaited(_translate.ready());
    text.addListener(_onMention);
    _goalSub = chat.goals.listen(_onGoal);
    unawaited(_live.setRoom(roomId));
    await chat.markRead(roomId);
    // slow mode count-down on the Send button
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      // a voice message has a longest length (the server refuses a longer one): at the limit it is sent as it is
      final max = _config.config?.chat.voiceMax ?? 120;
      if (recording && _media.recordedSeconds >= max) {
        say(t('app.recordLimit', {'n': max}));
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
    if (!_live.onScreen) return;   // (in a call, in another app: it is read when I'm back)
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
      say(e.message ?? t('auth.err.generic'));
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

  // ---- the text I didn't send: kept as I write, back when I open the chat again ----
  Timer? _draftTimer;

  void _onDraft() {
    if (editing != null) return;   // (that text belongs to a message already sent)
    _draftTimer?.cancel();
    // (an emptied box at once: it was sent, or wiped)
    if (text.text.isEmpty) {
      unawaited(chat.setDraft(roomId, ''));
    } else {
      _draftTimer = Timer(const Duration(milliseconds: 500), () => unawaited(chat.setDraft(roomId, text.text)));
    }
  }

  void _putDraft() {
    final d = chat.draftOf(roomId);
    if (d.isNotEmpty) text.value = TextEditingValue(text: d, selection: TextSelection.collapsed(offset: d.length));
  }

  // ---- the preview of a link while I write it (the server fetches the page; ✕ leaves it out) ----
  ApiMessagePreview? link;
  String? _linkUrl;
  final _linkOff = <String>{};
  Timer? _linkTimer;

  /// the first address in [s], without the full stop or bracket that ends the sentence
  void _onLink() {
    final url = chat.mayLink(roomId) && editing == null ? OcLinks.first(text.text) : null;
    if (url == _linkUrl) return;
    _linkUrl = url;
    _linkTimer?.cancel();
    if (link != null) {
      link = null;
      rebuildUi();
    }
    if (url == null || _linkOff.contains(url)) return;
    _linkTimer = Timer(const Duration(milliseconds: 600), () => unawaited(_loadLink(url)));
  }

  Future<void> _loadLink(String url) async {
    try {
      final at = OcLinks.uri(url);
      if (at == null) return;
      final p = await chat.linkPreview('$at');
      if (disposed || _linkUrl != url || p == null) return;
      link = ApiMessagePreview.fromJson({...p.toJson(), 'url': '$at'});
      rebuildUi();
    } on OcError {
      // (no preview: the link goes on its own)
    }
  }

  void removeLink() {
    if (_linkUrl case final u?) _linkOff.add(u);
    link = null;
    rebuildUi();
  }

  String linkTitle(ApiMessagePreview p) => p.title ?? p.site ?? p.url;

  /// "bbc.com": where the link goes, whatever name the page gives itself
  String linkSite(ApiMessagePreview p) => Uri.tryParse(p.url)?.host.replaceFirst(RegExp(r'^www\.'), '') ?? p.site ?? '';

  Future<void> openLink(ApiMessage m) => openUrl(m.preview?.url ?? '');

  Future<void> openUrl(String url) async {
    final u = OcLinks.uri(url);
    if (u == null) return;
    try {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {
      say(t('app.linkFailed'));
    }
  }

  // ---- pinned messages ----
  int _pinAt = 0;
  List<ApiMessage> get pinned => chat.pinnedMessages(roomId);
  int get pinAt => _pinAt < pinned.length ? _pinAt : 0;
  String get pinTitle => pinned.length < 2 ? t('app.pinnedMessage') : t('app.pinnedMessageN', {'i': pinAt + 1, 'n': pinned.length});

  /// tap on the bar: to that message; the next tap goes to the next one
  Future<void> openPinned() async {
    final list = pinned;
    if (list.isEmpty) return;
    final m = list[pinAt];
    _pinAt = (pinAt + 1) % list.length;
    rebuildUi();
    await goTo(m.id, ts: m.ts);
  }

  // ---- several messages picked: delete, copy or forward them together ----
  static const maxPicked = 30;
  final picked = <String>{};
  bool get picking => picked.isNotEmpty;
  bool canPick(ApiMessage m) => chat.stateOf(m) == null && !m.id.startsWith('local-') && m.ev == null && m.note == null;

  void pick(ApiMessage m) {
    if (!canPick(m)) return;
    if (!picked.remove(m.id)) {
      if (picked.length >= maxPicked) {
        say(t('app.selectMax', {'n': maxPicked}));
        return;
      }
      picked.add(m.id);
    }
    rebuildUi();
  }

  void stopPicking() {
    picked.clear();
    rebuildUi();
  }

  /// in the chat's order (one deleted meanwhile is left out)
  List<ApiMessage> get pickedMessages => [for (final m in chat.messages(roomId)) if (picked.contains(m.id)) m];

  bool get canCopyPicked => pickedMessages.isNotEmpty && pickedMessages.every(_copies);
  bool get canForwardPicked => pickedMessages.isNotEmpty && pickedMessages.every(canForward);

  Future<void> copyPicked() async {
    await Clipboard.setData(ClipboardData(text: [for (final m in pickedMessages) _words(m)].join('\n')));
    stopPicking();
    unawaited(HapticFeedback.selectionClick());
  }

  Future<void> forwardPicked() async {
    final list = pickedMessages;
    stopPicking();
    await _nav.navigateToForwardView(messages: list);
  }

  /// for everyone only when each one is mine (or I'm the team); the sheet is the question
  Future<void> deletePicked() async {
    final list = pickedMessages;
    if (list.isEmpty) return;
    final everyone = list.every((m) => m.call == null && (mine(m) || chat.canEdit));
    final how = await locator<MenuService>().show(
      title: list.length == 1 ? t('app.delete1') : t('app.deleteN', {'n': list.length}),
      closeLabel: t('md.close'),
      actions: [
        OcMenuAction(id: 'hide', label: t('chat.deleteForMe'), icon: Icons.delete_sweep_outlined, danger: true),
        if (everyone) OcMenuAction(id: 'delete', label: t('chat.delete'), icon: Icons.delete_outline_rounded, danger: true),
      ],
    );
    if (how == null) return;
    stopPicking();
    try {
      for (final m in list) {
        how == 'delete' ? await chat.remove(m) : await chat.hideForMe(m);
      }
    } on OcError catch (e) {
      say(e.offline || e.message == null ? t('chat.deleteFailed') : e.message!);
    }
  }

  /// Something that has to be known (a file too big, no microphone): a line over the message box, never a toast over the
  /// chat. It goes when I write or send, or after a while.
  String? note;
  Timer? _noteTimer;
  static const noteStays = Duration(seconds: 6);

  void say(String text) {
    if (disposed) return;
    _noteTimer?.cancel();
    _noteTimer = Timer(noteStays, unsay);
    note = text;
    rebuildUi();
  }

  void unsay() {
    _noteTimer?.cancel();
    if (note == null) return;
    note = null;
    rebuildUi();
  }

  void _onTyping() {
    unsay();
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
    _noteTimer?.cancel();
    _draftTimer?.cancel();
    _linkTimer?.cancel();
    _translate.tidy();
    if (_opened && editing == null) unawaited(chat.setDraft(roomId, text.text));
    unawaited(_media.stopPlaying());
    _forget(draft);
    if (_media.recording) unawaited(_media.cancelRecording());
    holdOffset.dispose();
    _tick?.cancel();
    unawaited(_live.setRoom(null));
    _live.removeListener(_onChange);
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
          : chat.lastSeenOf(r.uid);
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

  /// C12: the match's statistics, line-ups and timeline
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
    if (msg.reply?.id case final id?) await goTo(id);
  }

  /// To the message [id], lit for a moment: from what is loaded, else older pages are brought (back to its time [ts],
  /// when it is known).
  Future<void> goTo(String id, {int? ts}) async {
    bool here() => chat.messages(roomId).any((x) => x.id == id);
    try {
      if (ts != null && !here()) await chat.reachWithContext(roomId, ts);
      for (var page = 0; !here() && page < 25; page++) {
        if (!await chat.loadOlder(roomId)) break;
      }
    } on OcError {
      // (offline: only what is on the phone)
    }
    if (!here()) {
      say(t('chat.quoteGone'));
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
      final at = chat.timeOf(m), d = DateTime.fromMillisecondsSinceEpoch(at);
      if (day == null || d.year != day.year || d.month != day.month || d.day != day.day) {
        day = d;
        out.add(OcDayItem(OcFormat.day(d, now, today: t('time.today'), yesterday: t('time.yesterday'))));
      }
      if (!newShown && !readingDown && _seenAtOpen > 0 && m.ts > _seenAtOpen && m.by != chat.uid && m.ev == null && m.note == null) {
        newShown = true;
        out.add(const OcNewItem());
      }
      if (m.ev != null) {
        out.add(OcEventItem(m));
        continue;
      }
      if (m.note != null) {
        out.add(OcNoteItem(chat.noteLine(m), icon: m.note!.k == ApiMessageNoteK.call ? (m.note!.kind == ApiMessageCallKind.video ? Icons.videocam_outlined : Icons.call_outlined) : Icons.timer_outlined));
        continue;
      }
      bool same(ApiMessage? o) => o != null && o.ev == null && o.note == null && o.by == m.by && (chat.timeOf(o) - at).abs() < 5 * 60 * 1000 && _sameDay(chat.timeOf(o), at);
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
      say(e.message ?? t('auth.err.generic'));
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

  String time(ApiMessage m) => OcFormat.timeMs(chat.timeOf(m));

  /// my message's ticks (clock while sending)
  OcTick? tick(ApiMessage m) {
    if (!mine(m)) return null;
    if (chat.stateOf(m) == OcSendState.pending) return OcTick.pending;
    if (chat.stateOf(m) == OcSendState.failed) return null;
    return chat.tickOf(roomId, m);
  }

  bool failed(ApiMessage m) => chat.stateOf(m) == OcSendState.failed;

  List<OcReaction> reactions(ApiMessage m) => [
    for (final k in {...ChatService.reactionEmoji.keys, ...m.reactions.keys})
      if ((m.reactions[k]?.length ?? 0) > 0) OcReaction(key: k, emoji: ChatService.emojiOf(k), count: m.reactions[k]!.length, mine: m.reactions[k]![chat.uid] == true),
  ];

  /// "fire"; an emoji without a name says itself (screen readers know them)
  String reactionName(String key) => ChatService.reactionEmoji.containsKey(key) ? t('react.$key') : key;
  String reactionLabel(OcReaction r) => t(r.mine ? 'chat.reactionsAriaMine' : 'chat.reactionsAria', {'n': r.count, 'name': reactionName(r.key)});
  String otherReactions(int n) => t('react.others', {'n': n});

  String? quoteName(ApiMessage m) => m.reply == null ? null : chat.nameOf(m.reply!.by);

  /// an answer to a story: whose story it was ("Your story" / "Ana’s story") and what it was
  String storyQuoteName(ApiMessage m) =>
      m.by == chat.uid ? t('stories.theirStory', {'name': chat.nameOf(personId).split(' ').first}) : t('stories.yourStory');
  String storyQuoteText(ApiMessage m) => switch (m.story?.kind) {
        ApiMessageStoryKind.photo => t('stories.photo'),
        ApiMessageStoryKind.video => t('stories.video'),
        _ => t('stories.text'),
      };
  /// How the message [m] looks when it is answered: its words in one line, what it is, and its picture (the real one
  /// when it is on this phone or loads by itself; a quote never starts a download).
  OcQuoteLook quoteLook(ApiMessage m) {
    final locked = m.locked != null || m.expired != null;
    ImageProvider? image;
    if (!locked && m.image != null && photoReady(m)) image = OcMediaSource.image(photoUrl(m));
    if (!locked && (m.sticker?.isNotEmpty ?? false)) image = OcMediaSource.image(fileUrl(m.sticker!));
    if (OcGif.of(m) case final gif? when gifLoads(m)) image = OcMediaSource.image(gif.url);
    return OcQuoteLook(
      text: chat.messagePreview(m),
      icon: _quoteIcon(
        m.image != null || m.once != null
            ? ApiReplyRefKind.photo
            : m.video != null
            ? ApiReplyRefKind.video
            : m.voice != null
            ? ApiReplyRefKind.voice
            : m.doc != null
            ? ApiReplyRefKind.doc
            : m.expired ?? m.locked?.kind,
        link: m.preview != null,
        sticker: m.sticker != null,
        gif: m.gif != null,
      ),
      image: image,
      thumb: locked ? null : m.image?.thumb ?? m.video?.thumb ?? m.preview?.image,
    );
  }

  /// The quote in [m]: its words as they were when it was answered; its picture from the message itself when this
  /// phone has it, else the small one that came with the quote.
  OcQuoteLook quoteOf(ApiMessage m) {
    final q = m.reply!, from = chat.held(q.id), look = from == null ? null : quoteLook(from);
    final seconds = q.dur == null ? '' : ' · ${OcFormat.duration(q.dur!)}';
    return OcQuoteLook(
      text: q.text.isNotEmpty
          ? OcPlace.quoted(q.text, t('place.label')).replaceAll('\n', ' ')
          : look != null && look.text.isNotEmpty
          ? look.text
          : switch (q.kind) {
              ApiReplyRefKind.photo => t('chat.photo'),
              ApiReplyRefKind.voice => '${t('chat.voice')}$seconds',
              ApiReplyRefKind.video => '${t('chat.video')}$seconds',
              ApiReplyRefKind.doc => t('chat.document'),
              _ => t('chat.quoteGone'),
            },
      icon: look?.icon ?? _quoteIcon(q.kind),
      image: look?.image,
      thumb: look?.thumb ?? q.thumb,
    );
  }

  static IconData? _quoteIcon(ApiReplyRefKind? kind, {bool link = false, bool sticker = false, bool gif = false}) => switch (kind) {
        ApiReplyRefKind.photo => Icons.photo_outlined,
        ApiReplyRefKind.video => Icons.videocam_outlined,
        ApiReplyRefKind.voice => Icons.mic_none_rounded,
        ApiReplyRefKind.doc => Icons.description_outlined,
        _ => gif ? Icons.gif_box_outlined : sticker ? Icons.emoji_emotions_outlined : link ? Icons.link_rounded : null,
      };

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
  /// (one removed to free space waits for a tap, mine too)
  bool photoLoads(ApiMessage m) => _loaded.contains(m.id) || (!_e2ee.freed(m.image?.url ?? '') && (_data.autoLoadPhotos || mine(m)));

  /// encrypted photos being downloaded, and the ones whose download failed (a tap tries again)
  final _fetchingPhoto = <String>{}, _failedPhoto = <String>{};
  /// the photo is on screen in full (not a preview waiting for a tap or a download)
  bool photoReady(ApiMessage m) => photoLoads(m) && !m.image!.url.startsWith('sealed:');

  /// The photo's address. An encrypted one not on the phone yet (`sealed:`) starts downloading here when photos load
  /// by themselves (or after a tap); it shows once it is decrypted.
  String photoUrl(ApiMessage m) {
    final u = m.image!.url;
    if (!u.startsWith('sealed:')) return fileUrl(u);
    if (photoLoads(m) && !_fetchingPhoto.contains(m.id) && !_failedPhoto.contains(m.id)) {
      _fetchingPhoto.add(m.id);
      // (asked while the bubble is drawn: it starts right after)
      scheduleMicrotask(() => unawaited(_openPhoto(m, u)));
    }
    return u;
  }

  Future<void> _openPhoto(ApiMessage m, String sealed) async {
    String? at;
    var stopped = false;
    final watch = _transfers.begin(m.id, step: OcStep.moving);
    try {
      at = await _e2ee.openSealed(sealed, watch: watch);
    } on OcStopped {
      stopped = true;
    } catch (_) {
      at = null;
    } finally {
      _transfers.end(m.id, watch);
    }
    _fetchingPhoto.remove(m.id);
    if (at == null) {
      _failedPhoto.add(m.id);
      if (!stopped && _loaded.contains(m.id)) say(t('media.err.download'));
    }
    rebuildUi();
  }

  // ---- files on their way: the ring on a photo, a video, a document, a voice message ----
  final _transfers = locator<TransferService>();

  /// The file of [m]: mine going (stop it, or try again when it was refused), or one coming. Null: nothing to say about it.
  OcMoving? moving(ApiMessage m) {
    final state = chat.stateOf(m), id = m.clientId;
    if (state != null && id != null) {
      final failed = state == OcSendState.failed;
      return OcMoving(
        on: _transfers.of(id),
        // (one of several photos: "2 of 4 · 1.2 MB of 3.4 MB")
        text: switch (chat.albumPlace(m)) {
          (final at, final of) => (now) => '${t('up.of', {'a': at, 'b': of})} · ${transferText(now)}',
          null => transferText,
        },
        waiting: !failed,
        onStop: failed ? null : () => chat.discard(m),
        stopLabel: t('up.stop'),
        onRetry: failed ? () => unawaited(retry(m, 'retry')) : null,
        retryLabel: t('mp.retry'),
      );
    }
    return OcMoving(on: _transfers.of(m.id), text: transferText, onStop: () => _transfers.stop(m.id), stopLabel: t('up.stop'));
  }

  /// "Didn't send this one · Tap to try again", or why the server refused it
  String failedText(ApiMessage m) => '${chat.whyNot(m) ?? t('app.didntSend')} · ${t('app.tapRetry')}';

  /// a photo, a video or a GIF in this chat that the viewer can show
  bool canView(ApiMessage m) {
    if (m.locked != null || m.expired != null || m.once != null || hidden(m) || chat.hidesAuthor(roomId, m.by)) return false;
    if (m.image case final i?) return i.url.isNotEmpty || i.thumb != null;
    return m.video != null ? m.video!.url.isNotEmpty : OcGif.of(m) != null;
  }

  /// what a picture is called in [spots]: the same before and after it is sent
  static String spotOf(ApiMessage m) => m.clientId ?? m.id;
  final spots = OcMediaSpots();
  late final OcGallery gallery = ConversationGallery(this);

  /// The viewer is at this message: the list goes there at once, behind it (a count the list watches).
  String? followId;
  int follows = 0;
  void follow(String id) {
    final m = chat.messages(roomId).where((m) => spotOf(m) == id).firstOrNull;
    if (m == null) return;
    // (seen in the viewer: its bubble shows it too)
    if (m.image != null || m.gif != null) _loaded.add(m.id);
    followId = m.id;
    follows++;
    rebuildUi();
  }

  /// an encrypted photo for the viewer: the message has its address once it is here
  Future<void> bringPhoto(ApiMessage m) async {
    _loaded.add(m.id);
    if (!m.image!.url.startsWith('sealed:') || !_fetchingPhoto.add(m.id)) return;
    _failedPhoto.remove(m.id);
    await _openPhoto(m, m.image!.url);
  }

  bool photoFailed(ApiMessage m) => _failedPhoto.contains(m.id);

  /// "Today, 14:20"
  String when(ApiMessage m) => '${OcFormat.day(DateTime.fromMillisecondsSinceEpoch(chat.timeOf(m)), DateTime.now(), today: t('time.today'), yesterday: t('time.yesterday'))}, ${time(m)}';

  Future<void> openMedia(ApiMessage m) async {
    if (!canView(m)) return;
    focus.unfocus();
    await _nav.navigateToMediaViewerView(gallery: gallery, start: spotOf(m));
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

  /// "1.5×" on the message in the player
  String? voiceSpeed(ApiMessage m) => isLoaded(m) ? '${_media.speed.toStringAsFixed(_media.speed % 1 == 0 ? 0 : 1)}×' : null;
  Future<void> nextVoiceSpeed() => _media.nextSpeed();

  /// drag or tap on the waveform: go there ([fraction] 0–1)
  Future<void> seekVoice(ApiMessage m, double fraction) async {
    if (m.voice == null || m.voice!.url.isEmpty || m.voice!.url.startsWith('sealed:')) return;
    try {
      await _media.seek(fileUrl(m.voice!.url), Duration(milliseconds: (m.voice!.dur * 1000 * fraction.clamp(0.0, 1.0)).round()));
    } catch (_) {
      say(t('app.voiceFailed'));
    }
  }

  /// voice messages being brought back
  final _opening = <String>{};

  Future<void> playVoice(ApiMessage m) async {
    if (m.voice == null || m.voice!.url.isEmpty) return; // (still sending)
    var url = m.voice!.url;
    if (url.startsWith('sealed:')) {
      // (removed to free space: brought back, then played)
      if (!_opening.add(m.id)) return;
      final watch = _transfers.begin(m.id, step: OcStep.moving);
      try {
        url = await _e2ee.openSealed(url, watch: watch) ?? '';
      } on OcStopped {
        return;
      } catch (_) {
        url = '';
      } finally {
        _opening.remove(m.id);
        _transfers.end(m.id, watch);
      }
      if (url.isEmpty) return say(t('media.err.download'));
    }
    try {
      await _media.toggle(fileUrl(url));
    } catch (_) {
      say(t('app.voiceFailed'));
    }
  }

  // ---- a voice message as text: written down by this phone when I ask ----
  /// what [m] says, when it is written down and not hidden
  String? voiceWords(ApiMessage m) {
    final had = _voice.of(m.id);
    return had == null || !had.open || (_voice.state(m.id)?.busy ?? false) ? null : had.text;
  }

  /// why there is no text, after I asked
  String? voiceProblem(ApiMessage m) => switch (_voice.state(m.id)) {
        OcVoiceTextState.none => t('voiceText.none'),
        OcVoiceTextState.later => t('voiceText.later'),
        OcVoiceTextState.off => t('voiceText.off'),
        OcVoiceTextState.failed => t('voiceText.failed'),
        _ => null,
      };

  /// the words under it, and what a tap on them does (null: busy); no line when this phone can't, or it isn't sent yet
  ({String label, VoidCallback? tap})? voiceAction(ApiMessage m) {
    final had = _voice.of(m.id), state = _voice.state(m.id);
    if (m.voice == null || m.voice!.url.isEmpty || m.id.startsWith('local-') || (!_voice.can && had == null)) return null;
    return switch (state) {
      OcVoiceTextState.reading => (label: t('voiceText.reading'), tap: null),
      OcVoiceTextState.getting => (label: t('voiceText.getting'), tap: null),
      OcVoiceTextState.none when _voice.langs.length > 1 => (label: t('voiceText.other'), tap: () => writeVoice(m, other: true)),
      != null => (label: t('voiceText.again'), tap: () => writeVoice(m)),
      _ when had != null => (label: t(had.open ? 'voiceText.hide' : 'voiceText.show'), tap: () => _voice.show(m.id, !had.open)),
      _ => (label: t('voiceText.show'), tap: () => writeVoice(m)),
    };
  }

  /// the permission, the language (asked once, then kept; [other]: asked again), then the phone writes
  Future<void> writeVoice(ApiMessage m, {bool other = false}) async {
    if (!await locator<PermissionFlow>().ensure(OcPermission.speech)) return;
    var lang = other ? null : _voice.lang;
    if (lang == null) {
      final picked = await _nav.navigateToVoiceLangView();
      if (picked is! OcVoiceLang) return;
      lang = picked;
    }
    await _voice.write(m, lang);
  }

  // ---- J9 a message in another language: in its place, when I ask ----
  /// what the bubble of [m] says: the translation, or its own text (also while searching: that is what is searched)
  String shownText(ApiMessage m) {
    final had = searching ? null : _translate.of(m);
    return had != null && had.open ? had.text : m.text;
  }

  /// words of someone else that can be translated here (a card, a poll or an emoji can't)
  bool canTranslate(ApiMessage m) =>
      !chat.guest &&
      !mine(m) &&
      m.locked == null &&
      m.expired == null &&
      m.call == null &&
      m.gif == null &&
      m.once == null &&
      m.note == null &&
      m.ev == null &&
      !ChatService.isCard(m) &&
      _hasWords.hasMatch(m.text.replaceAll(_links, '')) &&
      _translate.langs(roomId).isNotEmpty;
  static final _hasWords = RegExp(r'\p{L}{2}', unicode: true), _links = RegExp(r'https?://\S+');

  /// the line under it: whose translation it is and from what, how it goes, or why there is none
  ({String text, String? action, VoidCallback? tap})? translation(ApiMessage m) {
    if (searching) return null;
    final how = _translate.status(m.id), had = _translate.of(m);
    if (how != null) {
      final lang = how.lang ?? '';
      return switch (how.state) {
        OcTrState.busy => (text: t('tr.busy'), action: null, tap: null),
        OcTrState.getting => (text: t('tr.getting'), action: null, tap: null),
        OcTrState.failed => (text: how.message ?? t('tr.failed'), action: t('tr.again'), tap: () => translate(m)),
        final s => (
            text: switch (s) { OcTrState.same => t('tr.same', {'lang': lang}), OcTrState.cant => t('tr.cant', {'lang': lang}), _ => t('tr.unknown') },
            action: t('tr.close'),
            tap: () => _translate.forget(m.id),
          ),
      };
    }
    if (had == null) return null;
    final by = had.google ? (had.from.isEmpty ? t('tr.googleOnly') : t('tr.google', {'lang': had.from})) : t('tr.phone', {'lang': had.from});
    return (text: had.open ? by : t('tr.originalText'), action: t(had.open ? 'tr.original' : 'tr.show'), tap: () => _translate.show(m, !had.open));
  }

  /// into the language of the last time, else the app's ([other], or none of them: asked)
  Future<void> translate(ApiMessage m, {bool other = false}) async {
    final had = _translate.of(m);
    if (!other && had != null) return _translate.show(m, true);
    var to = other ? null : _translate.into(roomId);
    if (to == null) {
      final picked = await _nav.navigateToTranslateLangView(room: roomId);
      if (picked is! OcTrLang) return;
      to = picked;
      if (had != null && had.to == to.code) return _translate.show(m, true);
    }
    await _translate.translate(m, roomId, to, download: _mayDownload);
  }

  /// [m] is on the screen: in a chat translated by itself it is its turn
  void autoTranslate(ApiMessage m) {
    if (!searching && _translate.auto(roomId) && canTranslate(m)) _translate.wanted(m, roomId, download: (lang, mb) async => _askedFor.add(lang) && await _mayDownload(lang, mb));
  }

  /// (nobody tapped: a language to download is asked about once)
  final _askedFor = <String>{};

  Future<bool> _mayDownload(String lang, int mb) async =>
      (await _dialogs.showCustomDialog(
        variant: DialogType.confirm,
        title: t('tr.getTitle'),
        description: t('tr.getText', {'lang': lang, 'mb': mb}),
        mainButtonTitle: t('tr.get'),
        secondaryButtonTitle: t('search.cancel'),
      ))
          ?.confirmed ==
      true;

  // ---- C8 stickers in the chat: the tray in place of the keyboard ----
  bool stickersOpen = false;
  OcStickerTab stickerTab = OcStickerTab.emoji;
  List<ApiMySticker> myStickers = const [];
  bool _myStickersLoaded = false;

  /// emoji: wherever I may write
  bool get canEmoji => !chat.guest && chat.canPost && gate == null;

  /// stickers too, but not while changing a message
  bool get canSticker => canEmoji && editing == null;

  /// the tab that is open: the one I chose last, when it is there
  OcStickerTab get trayTab => !canSticker || (stickerTab == OcStickerTab.gif && !canGif) ? OcStickerTab.emoji : stickerTab;

  /// how high the keyboard was: the tray takes the same room, so nothing jumps
  static double keyboardHeight = 0;

  void insertEmoji(String e) => OcTextEdit.insert(text, e);
  void deleteBack() => OcTextEdit.deleteBack(text);
  List<ApiTeamSticker> get teamStickers => _config.config?.stickers ?? const [];

  /// the keyboard is up for a message again: the tray leaves its place
  void _onFocus() {
    if (!focus.hasFocus || !stickersOpen) return;
    stickersOpen = false;
    gifSearching = emojiSearching = false;
    rebuildUi();
  }

  Future<void> toggleStickers() async {
    stickersOpen = !stickersOpen;
    if (stickersOpen) {
      focus.unfocus();
      rebuildUi();   // (at once, while the keyboard still covers its place; my stickers come later)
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

  // ---- GIFs: a tab of the same tray ----
  /// GIFs here: the server has a key for them, and photos may be sent
  bool get canGif => canSticker && locator<GifService>().on && chat.canAttach(roomId);

  /// the search box of the GIFs has the keyboard: the message box makes room for them
  bool gifSearching = false;
  void searchingGifs(bool on) {
    if (gifSearching == on) return;
    gifSearching = on;
    rebuildUi();
  }

  /// the same for the emoji: one row of them fits, under the message box
  bool emojiSearching = false;
  void searchingEmoji(bool on) {
    if (emojiSearching == on) return;
    emojiSearching = on;
    rebuildUi();
  }

  Future<void> sendGif(OcGif gif) => _sendCard((quote) => chat.sendGif(roomId, gif, replyTo: quote));

  /// a GIF waits for a tap on mobile data, as photos do (the same setting); mine is on its way from here anyway
  bool gifLoads(ApiMessage m) => _loaded.contains(m.id) || _data.autoLoadPhotos || mine(m);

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
      say(e.message ?? t('chat.sendFailed'));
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
      say(t('app.recordFailed'));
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
      say(t('app.recordFailed'));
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
      say(t('app.recordShort'));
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
      say(t('app.voiceFailed'));
    }
  }

  Future<void> seekDraft(double fraction) async {
    final url = draftUrl, d = draft;
    if (url == null || d == null) return;
    try {
      await _media.seek(url, Duration(milliseconds: (d.seconds * 1000 * fraction.clamp(0.0, 1.0)).round()));
    } catch (_) {
      say(t('app.voiceFailed'));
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
      say(t('app.recordShort'));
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
      say(e.message ?? t('chat.sendFailed'));
    }
  }

  // ---- polls ----
  Future<void> newPoll() async {
    final r = await _nav.navigateToPollNewView(room: roomId);
    if (r is OcNewPoll) await _sendCard((quote) => chat.sendPoll(roomId, r.question, r.options, multi: r.multi, replyTo: quote));
  }

  String pollHint(OcPoll p) => t(p.multi ? 'poll.many' : 'poll.one');
  String pollVotes(OcPoll p) => p.people == 0 ? t('poll.none') : '${p.people == 1 ? t('poll.vote1') : t('poll.votes', {'n': p.people})} · ${t('poll.view')}';
  List<OcPollRow> pollRows(OcPoll p) {
    final mine = p.choiceOf(chat.uid);
    return [for (final (i, x) in p.options.indexed) (label: x, count: p.voters[i].length, mine: mine.contains(i), semantics: t('poll.of', {'label': x, 'n': p.voters[i].length, 'total': p.people}))];
  }

  /// whoever reads the chat as a member votes (a channel's readers too), once the poll has reached the server
  bool canVote(ApiMessage m) => canReact && !m.id.startsWith('local-');
  Future<void> votePoll(ApiMessage m, OcPoll p, int i) => _guard(() => chat.vote(m.id, p.tapped(chat.uid, i)));
  Future<void> openVotes(ApiMessage m) => _nav.navigateToPollVotesView(messageId: m.id);

  // ---- a place, a contact ----
  Future<void> _newPlace() async {
    if (!await locator<PermissionFlow>().ensure(OcPermission.location)) return;
    final p = await _nav.navigateToPlaceSendView(room: roomId);
    if (p is OcPlace) await _sendCard((quote) => chat.sendPlace(roomId, p, replyTo: quote));
  }

  Future<void> _newContact() async {
    final id = await _nav.navigateToContactPickView(room: roomId);
    if (id is String) await _sendCard((quote) => chat.sendContact(roomId, id, replyTo: quote));
  }

  /// [send] a poll, a place or a person: with the message I was answering, whose bar goes away
  Future<void> _sendCard(Future<void> Function(ApiMessage? quote) send) async {
    final quote = replyTo;
    replyTo = null;
    sends++;
    rebuildUi();
    await _guard(() => send(quote));
  }

  String placeTitle(OcPlace p) => p.name.isEmpty ? t('place.label') : p.name;
  List<String> placeLines(OcPlace p) => [p.coordinates, if (p.acc case final a?) t('place.accuracy', {'n': OcPlace.metres(a)})];
  Future<void> openPlace(OcPlace p) async {
    if (!await locator<PlaceService>().open(p)) say(t('place.noMaps'));
  }

  /// the person as they are now; until their profile is here, the name that came with the message
  ({String name, String? handle, String? gradient, String? photo}) contactOf(ApiMessage m) {
    final id = m.contact!.uid, p = chat.profiles[id], pic = chat.personPicture(id);
    return (
      name: p?.name ?? (pic.name == '…' && m.text.isNotEmpty ? m.text : pic.name),
      handle: (p?.username ?? '').isEmpty ? null : '@${p!.username}',
      gradient: pic.gradient,
      photo: pic.photo,
    );
  }

  Future<void> openContact(ApiMessage m) => _nav.navigateToPersonView(uid: m.contact!.uid);

  // ---- view once ----
  /// what the bubble of a view-once photo says
  String onceText(ApiMessage m) => switch (chat.onceState(m)) {
        OcOnceState.ready => t('once.view'),
        OcOnceState.opened => t('once.opened'),
        OcOnceState.expired => t('once.expired'),
        OcOnceState.sent => m.once!.by.isEmpty ? t('once.toggle') : OcRoomIds.pmUid(roomId) != null ? t('once.opened') : t('once.openedBy', {'n': m.once!.by.length}),
      };

  bool onceReady(ApiMessage m) => chat.onceState(m) == OcOnceState.ready;

  /// opened, or too late: nothing left of it
  bool onceDone(ApiMessage m) => !onceReady(m) && (!mine(m) || m.once!.by.isNotEmpty || m.once!.over == true);

  Future<void> openOnce(ApiMessage m) async {
    if (onceReady(m)) await _nav.navigateToOnceViewerView(message: m, title: author(m), subtitle: time(m));
  }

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
    if (editing != null) {
      editing = null;
      _putDraft();   // (what I was writing before I changed that message)
    }
    rebuildUi();
  }

  /// the bar over the composer: replying to someone, or changing my message
  bool get hasBar => replyTo != null || editing != null;
  /// the name over the quote, as in the bubble: "You", "Kofi"; "Editing" when I change a message
  String get replyTitle => editing != null
      ? t('app.editing')
      : replyTo == null
      ? ''
      : chat.nameOf(replyTo!.by);

  /// read aloud: "Replying to Kofi"
  String? get replyLabel => replyTo == null ? null : t('chat.replyingTo', {'name': mine(replyTo!) ? t('chat.you') : author(replyTo!)});
  OcQuoteLook get replyLook => quoteLook(editing ?? replyTo!);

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

  /// the team answers in the team's name
  String get hint => room?.kind == OcRoomKind.sup ? t('app.replyAs', {'name': _config.config?.agentName ?? t('chat.agentDefault')}) : t('chat.placeholder');

  /// open reports on a message (the team)
  int reportsOf(ApiMessage m) => chat.canEdit ? (chat.reports[m.id] ?? 0) : 0;

  int get maxLength => chat.maxLength;
  int get slowLeft => chat.slowLeft(roomId);

  /// pictures allowed here (C6 comes with the photo picker)
  bool get canAttach => chat.canAttach(roomId);
  bool get canPoll => chat.canPoll(roomId);

  /// C6 + : a photo from the library or the camera; the text in the box goes with it as its caption
  /// a video (squeezed first) or a document: picked, then queued like a photo
  Future<void> _attachFile({required bool video, bool camera = false}) async {
    final caption = text.text.trim(), quote = replyTo;
    // (recording needs the camera and the microphone; the library needs nothing)
    if (camera && !(await locator<PermissionFlow>().ensure(OcPermission.camera) && await locator<PermissionFlow>().ensure(OcPermission.microphone))) return;
    try {
      if (video) {
        final path = await _media.pickVideoFile(camera: camera);
        if (path == null) return;
        final look = await _media.lookOf(path);
        text.clear();
        replyTo = null;
        sends++;
        rebuildUi();
        // (in the chat at once: it is made smaller and sent there)
        await chat.sendVideoFrom(roomId, path, look, caption: caption, replyTo: quote);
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
      say(t(e.key, e.args));
    } on OcError catch (e) {
      say(e.message ?? t('chat.sendFailed'));
    } catch (_) {
      say(t('app.pickFailed'));
    }
  }

  // ---- opening a video or a document: it is brought to the phone (checked), then shown ----
  final _bringing = <String, Future<String?>>{};

  /// The file of a video or a document, on the phone under its real name (the viewers need the extension); null when I stopped
  /// it. Throws when it can't be had. Asked twice: the same answer.
  Future<String?> bring(ApiMessage m) => _bringing[m.id] ??= _bring(m).whenComplete(() {
        _bringing.remove(m.id);   // (not returned: it would wait for itself)
      });

  Future<String?> _bring(ApiMessage m) async {
    final v = m.video, d = m.doc;
    var u = v?.url ?? d?.url ?? '';
    if (u.isEmpty) return null; // (still sending)
    final name = v != null ? 'video.mp4' : d!.name;
    final out = await ExpiryService.copyOf(m.id, name);
    if (out.existsSync()) return out.path;
    final watch = _transfers.begin(m.id, step: OcStep.moving);
    try {
      if (u.startsWith('sealed:')) {
        u = await _e2ee.openSealed(u, watch: watch) ?? '';
        if (u.isEmpty) throw const FormatException('not here');
      }
      if (u.startsWith('file:')) {
        await out.parent.create(recursive: true);
        await File.fromUri(Uri.parse(u)).copy(out.path);
      } else {
        await ExpiryService.keepCopy(m.id, name, await OcFileCrypto.openAway(await locator<ApiService>().download(fileUrl(u), watch: watch), sha: v?.sha256 ?? d?.sha256));
      }
      return out.path;
    } on OcStopped {
      return null;
    } finally {
      _transfers.end(m.id, watch);
    }
  }

  Future<void> openDocument(ApiMessage m) async {
    if ((m.doc?.url ?? '').isEmpty || _bringing.containsKey(m.id)) return;
    try {
      final path = await bring(m);
      if (path == null) return;
      final r = await OpenFile.open(path);
      if (r.type != ResultType.done) say(t('app.fileNoViewer'));
    } catch (_) {
      say(t('app.fileFailed'));
    }
  }

  Future<void> attach() async {
    final pick = await locator<MenuService>().show(
      align: OcMenuAlign.start,
      closeLabel: t('md.close'),
      grid: true,
      actions: [
        if (canAttach) ...[
          OcMenuAction(id: 'library', label: t('app.photoLibrary'), icon: Icons.photo_library_outlined),
          OcMenuAction(id: 'camera', label: t('app.camera'), icon: Icons.photo_camera_outlined),
          OcMenuAction(id: 'recordVideo', label: t('app.recordVideo'), icon: Icons.video_camera_back_outlined),
          OcMenuAction(id: 'video', label: t('chat.video'), icon: Icons.videocam_outlined),
          OcMenuAction(id: 'document', label: t('chat.document'), icon: Icons.description_outlined),
        ],
        if (canPoll) OcMenuAction(id: 'poll', label: t('poll.label'), icon: Icons.poll_outlined),
        if (chat.canSendPlace(roomId)) OcMenuAction(id: 'place', label: t('place.label'), icon: Icons.location_on_outlined),
        if (chat.canSendContact(roomId)) OcMenuAction(id: 'contact', label: t('contact.label'), icon: Icons.person_outline_rounded),
      ],
    );
    if (pick == null) return;
    if (pick == 'poll') return newPoll();
    if (pick == 'place') return _newPlace();
    if (pick == 'contact') return _newContact();
    if (pick == 'video' || pick == 'document' || pick == 'recordVideo') return _attachFile(video: pick != 'document', camera: pick == 'recordVideo');
    final camera = pick == 'camera';
    // (the library picker of iOS 14+ and Android needs no permission; the camera does)
    if (camera && !await locator<PermissionFlow>().ensure(OcPermission.camera)) return;
    final List<OcPickedPhoto> photos;
    try {
      photos = camera ? [?await _media.pickPhoto(camera: true)] : await _media.pickPhotos();
    } catch (_) {
      say(t('app.photoFailed'));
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
      final r = await _nav.navigateToPhotoEditorView(photo: photos.single, caption: caption, canOnce: chat.canOnce(roomId));
      if (r is! OcEditedPhoto) return;
      text.clear();
      replyTo = null;
      sends++;
      rebuildUi();
      await chat.sendPhoto(roomId, r.photo, caption: r.caption, replyTo: quote, once: r.once);
    } on OcError catch (e) {
      say(e.message ?? t('chat.sendFailed'));
    }
  }

  Future<void> send() async {
    final value = text.text;
    if (editing != null) return _saveEdit(value.trim());
    final problem = chat.problem(roomId, value.trim());
    if (problem != null) {
      say(problem);
      return;
    }
    final quote = replyTo, preview = link;
    text.clear();
    replyTo = null;
    sends++;
    rebuildUi();
    try {
      await chat.send(roomId, value, replyTo: quote, preview: preview);
    } on OcError catch (e) {
      say(e.offline ? t('chat.sendFailed') : (e.message ?? t('chat.sendFailed')));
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
      say(e.message ?? t('chat.sendFailed'));
    }
  }

  // ---- C2 message menu ----
  /// reacting: whoever may write, and also members of channels / a team-only lounge (they can't write but react)
  bool get canReact => chat.canEdit || const {null, OcGate.channel, OcGate.teamOnly}.contains(chat.gate(roomId));

  /// those of the row; before them mine, when it is another one
  List<({String key, String emoji, bool mine})> reactionChoices(ApiMessage m) => [
    for (final e in m.reactions.entries)
      if (e.value[chat.uid] == true && !ChatService.reactions.containsKey(e.key)) (key: e.key, emoji: ChatService.emojiOf(e.key), mine: true),
    for (final e in ChatService.reactions.entries) (key: e.key, emoji: e.value, mine: m.reactions[e.key]?[chat.uid] == true),
  ];

  Future<void> _saveEdit(String value) async {
    final m = editing!;
    if (value.isEmpty && m.image == null) return;
    final problem = value.isEmpty ? null : chat.problem(roomId, value);
    if (problem != null) {
      say(problem);
      return;
    }
    try {
      await chat.edit(m, value);
      text.clear();
      editing = null;
      _putDraft();
      rebuildUi();
    } on OcError catch (e) {
      say(e.message ?? t('chat.sendFailed'));
    }
  }

  bool _copies(ApiMessage m) => voiceWords(m) != null || m.text.isNotEmpty && m.call == null && m.gif == null;
  String _words(ApiMessage m) => voiceWords(m) ?? shownText(m);   // (what is on screen)

  /// whether [m] may leave this chat (its rule, and nothing locked or gone)
  bool canForward(ApiMessage m) {
    final g = chat.groupOf(roomId);
    return !chat.guest &&
        (chat.canEdit || (g == null ? (OcRoomIds.pmUid(roomId) == null || _config.config?.chat.pmForward == true) : g.forward)) &&
        m.locked == null &&
        m.expired == null &&
        m.call == null &&
        m.once == null &&
        !ChatService.isCard(m) &&
        m.note == null &&
        m.ev == null;
  }

  /// what can be done with [m] here
  List<OcMenuAction> actions(ApiMessage m) {
    final g = chat.groupOf(roomId);
    final pending = chat.stateOf(m) != null || m.id.startsWith('local-');
    if (pending) return const [];
    // a call line: only removed from this phone (nothing to reply to, copy or forward)
    if (m.call != null) return [OcMenuAction(id: 'hide', label: t('chat.deleteForMe'), icon: Icons.delete_sweep_outlined, danger: true)];
    return [
      if (chat.gate(roomId) == null) OcMenuAction(id: 'reply', label: t('chat.reply'), icon: Icons.reply_rounded),
      if (chat.canChange(m) && chat.gate(roomId) == null) OcMenuAction(id: 'edit', label: t('app.edit'), icon: Icons.edit_outlined),
      if (canForward(m)) OcMenuAction(id: 'forward', label: t('app.forward'), icon: Icons.shortcut_rounded),
      if (_copies(m)) OcMenuAction(id: 'copy', label: t('chat.copy'), icon: Icons.copy_rounded),
      if (m.voice != null && _voice.of(m.id) != null && _voice.langs.length > 1) OcMenuAction(id: 'voiceLang', label: t('voiceText.other'), icon: Icons.language_rounded),
      if (canTranslate(m)) ...[
        if (!(_translate.of(m)?.open ?? false)) OcMenuAction(id: 'translate', label: t('tr.do'), icon: Icons.translate_rounded),
        if (_translate.of(m) != null && _translate.langs(roomId).length > 1) OcMenuAction(id: 'translateTo', label: t('tr.other'), icon: Icons.language_rounded),
      ],
      if (!chat.guest && chat.canSave(m))
        chat.isSaved(m.id)
            ? OcMenuAction(id: 'unsave', label: t('app.unsave'), icon: Icons.bookmark_rounded)
            : OcMenuAction(id: 'save', label: t('app.save'), icon: Icons.bookmark_border_rounded),
      if (m.once == null && chat.canPinIn(roomId))
        chat.pinnedMessages(roomId).any((x) => x.id == m.id)
            ? OcMenuAction(id: 'unpin', label: t('app.unpin'), icon: Icons.push_pin_rounded)
            : OcMenuAction(id: 'pin', label: t('app.pinMessage'), icon: Icons.push_pin_outlined),
      if (!chat.guest) OcMenuAction(id: 'select', label: t('app.select'), icon: Icons.check_circle_outline_rounded),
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
        unawaited(HapticFeedback.selectionClick());   // (the bookmark by the time shows it)
      case 'copy':
        await Clipboard.setData(ClipboardData(text: _words(m)));
        unawaited(HapticFeedback.selectionClick());
      case 'translate':
        await translate(m);
      case 'translateTo':
        await translate(m, other: true);
      case 'voiceLang':
        await writeVoice(m, other: true);
      case 'forward':
        await _nav.navigateToForwardView(messages: [m]);
      case 'select':
        pick(m);
      case 'pin':
      case 'unpin':
        await _guard(() => chat.setPinned(m, action == 'pin'));   // (the bar shows it: no toast)
      case 'info':
        await _nav.navigateToMessageInfoView(roomId: roomId, messageId: m.id);
      case 'report':
        await _nav.navigateToReportView(roomId: roomId, messageId: m.id);
      case 'reported':
        break;   // (the menu says it)
      case 'mute':
        await _guard(() => chat.muteMember(m.by!, true));
      case 'unmute':
        await _guard(() => chat.muteMember(m.by!, false));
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
          await _guard(() => locator<RoomService>().member(g.id, m.by!, ApiRoomMemberInputAction.remove));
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
          } on OcError catch (e) {
            // (everyone sees a delete: without the server's yes it doesn't happen)
            say(e.offline || e.message == null ? t('chat.deleteFailed') : e.message!);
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
        if (ok?.confirmed == true) await _guard(() => chat.hideForMe(m));   // (it leaves the chat: no toast)
      default:
        if (ChatService.reactionEmoji.containsKey(action)) await react(m, action);
    }
  }

  Future<void> react(ApiMessage m, String key) async {
    if (!canReact) return;
    try {
      await chat.react(m, key);
    } on OcError catch (e) {
      say(e.message ?? t('chat.reactionFailed'));
    }
  }

  Future<void> _guard(Future<void> Function() work) async {
    try {
      await work();
    } on OcError catch (e) {
      say(e.message ?? t('auth.err.generic'));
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
        await runBusyFuture(_guard(() => chat.join(g.id)));
      case OcGate.invited:
        if (second) {
          await runBusyFuture(_guard(() => chat.leave(g!.id)));
          _nav.back();
        } else {
          await runBusyFuture(_guard(() => chat.join(g!.id)));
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

  /// a call in this group: its members who may write in it (the team's accounts don't take part)
  bool get canCallGroup {
    final g = room?.group;
    return OcFeatures.calls && g != null && !room!.channel && g.status == ApiGroupStatus.member && g.canPost && !chat.canEdit;
  }

  Future<void> voiceCall() => canCallGroup ? _callGroup(false) : locator<CallService>().start(room!.uid!);
  Future<void> videoCall() => canCallGroup ? _callGroup(true) : locator<CallService>().start(room!.uid!, video: true);

  /// the call that is on in this group, while I'm not in it
  ApiGroupCall? get liveCall => canCallGroup && !(_groupCalls.busy && _groupCalls.current!.info.room == roomId) ? _groupCalls.on[roomId] : null;
  Future<void> joinCall() => _groupCalls.join(roomId);

  /// who is in it: "Ana Test, Ben and 2 more"-like: their names, as many as fit
  String livePeople(ApiGroupCall c) => c.people.map((x) => chat.nameOf(x.uid)).join(', ');

  /// Calling a group reaches everybody in it: ask first. A call that is on is joined at once.
  Future<void> _callGroup(bool video) async {
    if (_groupCalls.on[roomId] != null) return joinCall();
    final big = (room!.group!.members) > GroupCallService.ringsUpTo;
    final r = await _dialogs.showCustomDialog(
      variant: DialogType.confirm,
      title: t('gcall.startTitle'),
      description: [t('gcall.startBody', {'n': GroupCallService.maxPeople, 'c': GroupCallService.maxCameras}), if (big) t('gcall.startBig')].join('\n\n'),
      mainButtonTitle: t(video ? 'gcall.startVideo' : 'gcall.startVoice'),
      secondaryButtonTitle: t('search.cancel'),
    );
    if (r?.confirmed == true) await _groupCalls.start(roomId, video: video);
  }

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
