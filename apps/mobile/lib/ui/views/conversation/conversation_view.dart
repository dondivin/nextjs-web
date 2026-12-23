import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../constants/oc_features.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'conversation_items.dart';
import 'conversation_viewmodel.dart';

/// C1 Conversation: one screen for every kind of chat.
class ConversationView extends StackedView<ConversationViewModel> {
  const ConversationView({super.key, required this.roomId, this.fromMinute, this.searchFor, this.atMessage});

  final String roomId;

  /// opened from a message the search found: its words, and the message
  final String? searchFor, atMessage;

  /// J13: open the match room read back from this minute (catch-up "Jump to 58'")
  final int? fromMinute;

  @override
  Widget builder(BuildContext context, ConversationViewModel m, Widget? child) {
    final p = context.oc;
    final r = m.room;
    final pic = m.picture;
    final sub = m.subtitle;
    final items = m.items;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(OcSpace.xs, OcSpace.xs, OcSpace.m, OcSpace.xs),
      child: Row(
        children: [
          OcBackButton(label: m.t('app.back'), onTap: m.back),
          Expanded(
            child: _HeaderTap(
              onTap: m.headerOpens ? m.openHeader : null,
              child: Row(
                children: [
                  if (r != null && !r.isMatch) ...[
                    OcAvatar(name: pic.name, gradient: pic.gradient, photo: pic.photo, online: pic.online, size: 40),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  m.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: OcType.heading.copyWith(fontSize: 17, color: p.ink),
                                ),
                              ),
                            ],
                          ),
                          if (sub.text.isNotEmpty)
                            Text(
                              sub.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OcType.meta.copyWith(fontSize: 13, color: sub.accent ? p.action : p.inkSoft),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!m.searching && m.canCall) ...[
            OcIconButton(key: const Key('call-video'), bare: true, icon: Icons.videocam_outlined, label: m.t('calls.videoCall'), onTap: m.videoCall),
            OcIconButton(key: const Key('call-voice'), bare: true, icon: Icons.call_outlined, label: m.t('calls.voiceCall'), onTap: m.voiceCall),
          ],
          if (!m.searching && r != null && m.gate != OcGate.signIn)
            OcIconButton(key: const Key('search-start'), bare: true, icon: Icons.search_rounded, label: m.t('app.searchChat'), onTap: m.startSearch),
          if (m.canTravel) OcIconButton(key: const Key('travel-start'), bare: true, icon: Icons.history_rounded, label: m.t('app.travel'), onTap: m.startTravel),
          // (the spoiler shield hides match scores: its button only while the matches are switched on)
          if (m.canShield && OcFeatures.matches)
            OcIconButton(
              key: const Key('spoiler-shield'),
              bare: true,
              icon: m.shield ? Icons.visibility_off_outlined : Icons.shield_outlined,
              label: m.shield ? m.t('app.shieldTurnOff') : m.t('app.shieldTurnOn'),
              onTap: m.toggleShield,
            ),
        ],
      ),
    );

    final match = r?.match;
    Widget body;
    if (r == null) {
      body = Center(
        child: OcEmptyState(icon: Icons.lock_outline_rounded, title: m.t('chat.roomUnavailable')),
      );
    } else if (r.group != null && !r.group!.canRead) {
      body = Center(
        child: OcEmptyState(icon: Icons.lock_outline_rounded, title: r.group!.description.isNotEmpty ? r.group!.description : m.t('groups.membersOnly')),
      );
    } else if (m.empty) {
      body = Center(
        child: OcEmptyState(icon: m.room?.channel == true ? Icons.campaign_outlined : Icons.waving_hand_outlined, title: m.emptyText.title, text: m.emptyText.body),
      );
    } else {
      body = _Messages(m: m, items: items);
    }

    final Widget bottom = m.searching
        ? SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.s, OcSpace.s),
              child: Row(
                children: [
                  Expanded(
                    child: OcSearchField(
                      key: const Key('search-field'),
                      controller: m.searchText,
                      hint: m.t('app.searchChat'),
                      onChanged: m.search,
                      clearLabel: m.t('app.search.clear'),
                      autofocus: true,
                    ),
                  ),
                  if (m.searchCount.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
                      child: Text(m.searchCount, style: OcType.meta.copyWith(color: context.oc.inkSoft)),
                    ),
                  OcIconButton(
                    key: const Key('search-older'),
                    icon: Icons.keyboard_arrow_up_rounded,
                    label: m.t('app.searchOlder'),
                    onTap: m.resultAt > 0 ? m.searchOlder : null,
                  ),
                  OcIconButton(
                    key: const Key('search-newer'),
                    icon: Icons.keyboard_arrow_down_rounded,
                    label: m.t('app.searchNewer'),
                    onTap: m.resultAt < m.results.length - 1 ? m.searchNewer : null,
                  ),
                  TextButton(
                    key: const Key('search-done'),
                    onPressed: m.stopSearch,
                    child: Text(
                      m.t('app.done'),
                      style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: context.oc.action),
                    ),
                  ),
                ],
              ),
            ),
          )
        : m.gate == null
        ? OcComposer(
            controller: m.text,
            focusNode: m.focus,
            hint: m.hint,
            onSend: m.send,
            sendLabel: m.t('chat.sendAria'),
            onAttach: m.canAttach ? m.attach : null,
            attachLabel: m.t('chat.attachAria'),
            maxLength: m.maxLength,
            slowLeft: m.slowLeft,
            onStickers: m.canSticker ? m.toggleStickers : null,
            stickersLabel: m.t('app.stickers'),
            stickersOpen: m.stickersOpen,
            onMic: m.canVoice && m.editing == null ? m.startRecording : null,
            micLabel: m.t('app.recordVoice'),
            onMicHoldStart: m.canVoice && m.editing == null ? m.holdStart : null,
            onMicHoldMove: m.holdMove,
            onMicRelease: m.holdRelease,
            holdBar: !m.holding
                ? null
                : OcHoldBar(time: m.recordTime, offset: m.holdOffset, cancelText: m.t('app.slideCancel'), lockText: m.t('app.slideLock')),
            recording: m.draft != null
                ? OcDraftBar(
                    peaks: m.draft!.peaks,
                    length: OcFormat.duration(m.draft!.seconds),
                    seconds: m.draft!.seconds,
                    playing: m.draftPlaying,
                    position: m.draftPosition,
                    onPlay: m.toggleDraft,
                    onSeek: m.seekDraft,
                    onDelete: m.discardDraft,
                    onSend: m.sendDraft,
                    deleteLabel: m.t('app.deleteRecording'),
                    sendLabel: m.t('chat.sendAria'),
                  )
                : !m.recording || m.holding
                ? null
                : OcRecordingBar(
                    time: m.recordTime,
                    levels: m.recordLevels,
                    onCancel: m.cancelRecording,
                    onSend: m.sendRecording,
                    onReview: m.reviewRecording,
                    reviewLabel: m.t('app.listenFirst'),
                    cancelLabel: m.t('app.deleteRecording'),
                    sendLabel: m.t('chat.sendAria'),
                  ),
            top: !m.hasBar
                ? null
                : OcReplyBar(
                    title: m.replyTitle,
                    text: m.replyLine,
                    onCancel: m.cancelReply,
                    cancelLabel: m.t('chat.cancelReply'),
                    icon: m.editing != null ? Icons.edit_outlined : null,
                  ),
          )
        : OcGateCard(
            icon: m.gateView.icon,
            text: m.gateView.text,
            action: m.gateView.action,
            onAction: m.gateAction,
            second: m.gateView.second,
            onSecond: () => m.gateAction(second: true),
            busy: m.isBusy,
          );

    final goal = m.goalMoment;
    final goalTeam = goal?.ev == null ? null : goal!.ev!.team;
    final Widget belowComposer = m.stickersOpen && m.canSticker
        ? ColoredBox(
            color: context.oc.card,
            child: SafeArea(
              top: false,
              child: OcStickerPanel(
                tab: m.stickerTab,
                onTab: m.pickStickerTab,
                recent: m.chat.recentStickers,
                team: m.teamStickers,
                mine: m.myStickers,
                onPick: m.sendSticker,
                fileUrl: m.fileUrl,
                labels: {
                  OcStickerTab.recent: m.t('app.stickers.recent'),
                  OcStickerTab.team: m.t('app.stickers.team'),
                  OcStickerTab.mine: m.t('app.stickers.mine'),
                },
                emptyLabel: m.t(m.stickerTab == OcStickerTab.mine ? 'app.stickers.noneMine' : 'app.stickers.none'),
              ),
            ),
          )
        : const SizedBox.shrink();
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          OcBackground(
            child: Column(
              children: [
                if (m.travelMin != null)
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.xs, OcSpace.s, OcSpace.s),
                      child: OcMinuteBar(
                        minute: m.travelMin!,
                        max: m.travelMax,
                        goals: m.goalMinutes,
                        onChanged: m.travelTo,
                        onLive: m.backToLive,
                        title: m.travelTitle,
                        liveLabel: m.t('app.backLive'),
                        backLabel: m.t('app.back'),
                      ),
                    ),
                  )
                else
                  SafeArea(bottom: false, child: header),
                if (match != null && m.travelMin == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.s),
                    child: OcMatchHeader(
                      home: match.home,
                      away: match.away,
                      homeLogo: match.hl,
                      awayLogo: match.al,
                      homeScore: m.shield ? null : match.hs,
                      awayScore: m.shield ? null : match.asValue,
                      status: m.matchStatus(match),
                      live: match.status == ApiMatchStatus.live,
                      onTap: m.openStats,
                      tapLabel: m.t('md.open'),
                    ),
                  ),
                Expanded(child: OcWallpaperView(child: body)),
                if (m.mentionPeople.isNotEmpty)
                  Padding(
                    key: const Key('mention-picker'),
                    padding: const EdgeInsets.fromLTRB(OcSpace.s, 0, OcSpace.s, OcSpace.xs),
                    child: OcSurface(
                      kind: OcSurfaceKind.card,
                      radius: 22,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final id in m.mentionPeople)
                            OcListRow(
                              leading: OcAvatar(
                                name: m.chat.nameOf(id),
                                gradient: m.chat.personPicture(id).gradient,
                                photo: m.chat.personPicture(id).photo,
                                size: 36,
                              ),
                              title: m.chat.nameOf(id),
                              onTap: () => m.pickMention(id),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (m.showPoll && !m.searching && m.travelMin == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.xs, OcSpace.m, OcSpace.xs),
                    child: OcPredictionCard(
                      key: const Key('poll'),
                      caption: m.pollCaption,
                      question: m.t('app.whoWins'),
                      options: m.pollOptions,
                      showShares: m.poll!.mine != null || !m.poll!.open,
                      footer: m.pollFooter,
                      onPick: m.poll!.open ? m.vote : null,
                      onMore: m.openPredictions,
                      moreLabel: m.t('app.myPredictions'),
                      onClose: m.closePoll,
                      closeLabel: m.t('md.close'),
                    ),
                  ),
                if (m.shield)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.xs, OcSpace.m, OcSpace.s),
                    child: OcNotice(text: m.t('app.shieldNotice'), kind: OcNoticeKind.info, icon: Icons.shield_outlined),
                  ),
                bottom,
                belowComposer,
              ],
            ),
          ),
          if (goal != null && goalTeam != null)
            Positioned.fill(
              child: OcGoalMoment(
                key: const Key('goal-moment'),
                team: goalTeam,
                teamLogo: goalTeam == match?.home
                    ? match?.hl
                    : goalTeam == match?.away
                    ? match?.al
                    : null,
                title: m.t('app.goal'),
                who: m.goalWho,
                line: m.goalLine,
                reactions: m.canReact ? m.goalReactions : const [],
                onReact: m.reactToGoal,
                onClose: m.closeGoal,
                closeLabel: m.t('app.backToRoom'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  ConversationViewModel viewModelBuilder(BuildContext context) => ConversationViewModel(roomId: roomId, fromMinute: fromMinute, searchFor: searchFor, atMessage: atMessage);

  @override
  void onViewModelReady(ConversationViewModel viewModel) => viewModel.open();
}

/// The message list: newest at the bottom; scrolling up loads older messages.
class _Messages extends StatefulWidget {
  const _Messages({required this.m, required this.items});
  final ConversationViewModel m;
  final List<OcItem> items;

  @override
  State<_Messages> createState() => _MessagesState();
}

class _MessagesState extends State<_Messages> {
  final _scroll = ScrollController();
  bool _away = false;
  int _countAway = 0;

  /// what I had sent when this list was last built (a new send: scroll down to it)
  int _sends = 0;

  /// the messages already on the list, and the ones that just arrived (they rise in; history does not)
  final _known = <String>{};
  final _fresh = <String>{};

  static String _keyOf(ApiMessage m) => m.clientId ?? m.id;

  /// the rows on screen, by message id (a quote tap scrolls to one)
  final _rows = <String, BuildContext>{};
  int _jumps = 0;

  /// Scroll until the row of [id] is built, then bring it to the middle. Older messages are further up the list.
  Future<void> _jumpTo(String id) async {
    for (var step = 0; step < 60 && mounted; step++) {
      final row = _rows[id];
      if (row != null && row.mounted) {
        final still = row.reduceMotion;
        await Scrollable.ensureVisible(row, alignment: .4, duration: still ? Duration.zero : OcMotion.sheet, curve: OcMotion.curve);
        return;
      }
      if (!_scroll.hasClients) return;
      final p = _scroll.position, next = (p.pixels + p.viewportDimension * .8).clamp(p.minScrollExtent, p.maxScrollExtent);
      if (next == p.pixels) return;
      _scroll.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  @override
  void initState() {
    super.initState();
    _sends = widget.m.sends;
    _scroll.addListener(() {
      final away = _scroll.offset > 400;
      if (away != _away) {
        setState(() {
          _away = away;
          _countAway = widget.items.length;
        });
      }
      if (!widget.m.readingDown && _scroll.position.extentAfter < 1500) widget.m.loadOlder();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() => _scroll.animateTo(0, duration: context.reduceMotion ? Duration.zero : OcMotion.sheet, curve: OcMotion.curve);

  @override
  Widget build(BuildContext context) {
    final m = widget.m, items = widget.items;
    final typers = m.chat.typers(m.roomId);
    final travel = m.readingDown; // (J13 a minute of the match, J8 a search result: read from there down)
    final showTyping = !travel && typers.isNotEmpty && !(m.room?.isPerson ?? true);
    final newCount = _away ? (items.length - _countAway).clamp(0, 999) : 0;
    // a quote was tapped: to the message it answers
    if (m.jumps != _jumps) {
      _jumps = m.jumps;
      final id = m.flashId;
      if (id != null) WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(id));
    }
    // I just sent something: show it, even if I had scrolled up
    if (m.sends != _sends) {
      _sends = m.sends;
      if (!travel) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients && _scroll.offset > 0) _toBottom();
        });
      }
    }
    // a message that is new on the list and was written just now rises in; older ones (history, paging) just are
    final now = DateTime.now().millisecondsSinceEpoch;
    final indexOf = <String, int>{};
    for (var n = 0; n < items.length; n++) {
      final it = items[n];
      if (it is! OcMessageItem) continue;
      final key = _keyOf(it.m);
      indexOf[key] = travel ? n : items.length - 1 - n + (showTyping ? 1 : 0);
      if (_known.add(key) && now - it.m.ts < 8000) _fresh.add(key);
    }
    if (_fresh.isNotEmpty) {
      final fresh = _fresh.toList();
      WidgetsBinding.instance.addPostFrameCallback((_) => _fresh.removeAll(fresh));
    }
    return Stack(
      children: [
        ListView.builder(
          controller: _scroll,
          reverse: !travel,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          findChildIndexCallback: (key) => key is ValueKey<String> ? indexOf[key.value] : null,
          padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, OcSpace.s),
          itemCount: items.length + (showTyping ? 1 : 0),
          itemBuilder: (context, i) {
            if (showTyping && i == 0) {
              return OcTypingRow(m.subtitle.text);
            }
            final item = travel ? items[i] : items[items.length - 1 - (i - (showTyping ? 1 : 0))];
            return switch (item) {
              OcDayItem(:final text) => OcDayChip(text),
              OcNewItem() => OcNewDivider(m.newMessages),
              OcStartItem(:final loading) =>
                loading ? const SizedBox(height: OcSpace.m) : OcSystemNote(m.startText),
              OcNoteItem(:final text, :final icon) => OcSystemNote(text, icon: icon),
              OcEventItem(m: final msg) when m.hidden(msg) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Center(
                  child: OcSpoilerPill(label: m.t('app.shieldTap'), onTap: () => m.reveal(msg)),
                ),
              ),
              OcEventItem(m: final msg) => OcEventRow(
                kind: m.eventKind(msg.ev!),
                minute: OcFormat.minute(msg.ev!.min, msg.ev!.x),
                title: m.eventTitle(msg.ev!),
                detail: m.eventDetail(msg.ev!),
                off: msg.ev!.off == true,
              ),
              OcMessageItem(m: final msg) => _MessageRow(key: ValueKey(_keyOf(msg)), m: m, item: item, arrives: _fresh.contains(_keyOf(msg))),
            };
          },
        ),
        if (_away && !travel)
          Positioned(
            right: OcSpace.l,
            bottom: OcSpace.l,
            child: OcPressable(
              onTap: _toBottom,
              label: m.t('chat.jumpAria'),
              child: OcSurface(
                kind: OcSurfaceKind.card,
                radius: 22,
                padding: EdgeInsets.symmetric(horizontal: newCount > 0 ? 12 : 10, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (newCount > 0) ...[
                      Text(m.t('app.newCount', {'n': newCount}), style: OcType.label.copyWith(color: context.oc.action)),
                      const SizedBox(width: 6),
                    ],
                    Icon(Icons.keyboard_arrow_down_rounded, color: context.oc.ink),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One message: avatar (others, shared rooms, last of a run), the bubble, swipe right to reply, long-press for C2.
class _MessageRow extends StatefulWidget {
  const _MessageRow({super.key, required this.m, required this.item, this.arrives = false});
  final ConversationViewModel m;
  final OcMessageItem item;

  /// written just now: it rises into the list (decided once, when the row is made)
  final bool arrives;

  @override
  State<_MessageRow> createState() => _MessageRowState();
}

class _MessageRowState extends State<_MessageRow> {
  late final bool _arrives = widget.arrives;
  double _dx = 0;
  static const _trigger = 56.0;

  /// the message as it sits in the list (where a long-press lifts it from), and hidden while its menu is open
  final _msgKey = GlobalKey();
  bool _lifted = false;

  // a big emoji springing out of the message when I react (double-tap or the menu)
  String? _burst, _burstKey;
  int _shots = 0;

  /// react with [key]; a new reaction of mine (not one taken back) gets the burst
  Future<void> _reactWith(String key) async {
    final m = widget.m, msg = widget.item.m;
    if (msg.reactions[key]?[m.chat.uid] != true) {
      setState(() {
        _burst = ChatService.reactionEmoji[key];
        _burstKey = key;
        _shots++;
      });
    }
    await m.react(msg, key);
  }

  _MessagesState? _list;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _list = context.findAncestorStateOfType<_MessagesState>();
    _list?._rows[widget.item.m.id] = context;
  }

  @override
  void dispose() {
    if (_list?._rows[widget.item.m.id] == context) _list?._rows.remove(widget.item.m.id);
    super.dispose();
  }

  Widget _bubble(BuildContext context, {bool inMenu = false}) {
    final m = widget.m, msg = widget.item.m, mine = m.mine(msg);
    final locked = m.lockedText(msg);
    Widget? media;
    if (locked != null) {
      media = Padding(
        padding: const EdgeInsets.all(6),
        child: OcMediaCard(text: locked, icon: msg.expired != null ? Icons.visibility_off_outlined : Icons.lock_outline_rounded),
      );
    } else if (msg.call != null) {
      media = Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: OcCallLine(
          key: Key('call-line-${msg.id}'),
          title: m.callTitle(msg),
          detail: m.callDetail(msg),
          video: m.callVideo(msg),
          out: m.callOut(msg),
          missed: m.callMissed(msg),
          mine: mine,
          onTap: inMenu || !m.canCall ? null : () => m.callBack(msg),
        ),
      );
    } else if (msg.image != null) {
      final url = m.photoUrl(msg), loads = m.photoReady(msg);
      media = OcPhotoView(
        url: loads ? url : '',
        tapToLoad: loads ? null : m.photoPill(msg),
        loading: m.photoBusy(msg),
        thumb: msg.image!.thumb,
        width: msg.image!.w,
        height: msg.image!.h,
        label: m.t('chat.viewImage'),
        heroTag: inMenu ? null : msg.id,
        onTap: inMenu ? null : () => loads ? m.openPicture(msg) : m.loadPhoto(msg),
      );
    } else if (msg.video != null) {
      media = OcVideoView(
        thumb: msg.video!.thumb,
        width: msg.video!.w,
        height: msg.video!.h,
        length: OcFormat.duration(msg.video!.dur),
        size: msg.video!.size == null ? null : OcFormat.size(msg.video!.size!),
        label: '${m.t('chat.video')} ${OcFormat.duration(msg.video!.dur)}',
        busy: m.isOpening(msg),
        onTap: inMenu || msg.video!.url.isEmpty ? null : () => m.openVideo(msg),
      );
    } else if (msg.doc != null) {
      final ext = msg.doc!.name.contains('.') ? msg.doc!.name.split('.').last.toUpperCase() : m.t('chat.document');
      media = Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: OcDocView(
          name: msg.doc!.name,
          detail: msg.doc!.size == null ? ext : '$ext · ${OcFormat.size(msg.doc!.size!)}',
          mime: msg.doc!.mime,
          mine: mine,
          label: '${m.t('chat.document')} ${msg.doc!.name}',
          busy: m.isOpening(msg),
          onTap: inMenu || msg.doc!.url.isEmpty ? null : () => m.openDocument(msg),
        ),
      );
    } else if (msg.voice != null) {
      media = Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: OcVoiceView(
          peaks: msg.voice!.peaks,
          length: OcFormat.duration(msg.voice!.dur),
          mine: mine,
          onPlay: () => m.playVoice(msg),
          playing: m.isPlaying(msg),
          position: inMenu ? null : m.voicePosition(msg),
          seconds: msg.voice!.dur,
          onSeek: inMenu ? null : (f) => m.seekVoice(msg, f),
          label: '${m.t('chat.voice')} ${OcFormat.duration(msg.voice!.dur)}',
        ),
      );
    }
    final reactions = m.reactions(msg);
    return OcBubble(
      mine: mine,
      text: msg.text,
      mentions: m.mentionNames,
      highlight: m.searching ? m.searchQuery : null,
      focused: !inMenu && m.searchHit?.id == msg.id,
      time: m.timeLabel(msg),
      author: widget.item.first && m.showAuthor(msg) ? m.author(msg) : null,
      authorColor: m.authorColor(msg),
      badge: m.staffBadge(msg) ? OcTag(m.t('chat.partnerTag')) : null,
      forwarded: msg.fwd == true ? m.t('fwd.label') : null,
      quote: msg.reply == null
          ? (msg.story == null
              ? null
              : OcReplyQuote(
                  name: m.storyQuoteName(msg),
                  text: m.storyQuoteText(msg),
                  mine: mine,
                  icon: msg.story!.kind == ApiMessageStoryKind.photo
                      ? Icons.photo_outlined
                      : msg.story!.kind == ApiMessageStoryKind.video
                      ? Icons.videocam_outlined
                      : Icons.text_fields_rounded,
                ))
          : OcReplyQuote(
              name: m.quoteName(msg)!,
              text: m.quoteText(msg),
              mine: mine,
              onTap: inMenu ? null : () => m.openQuote(msg),
              icon: msg.reply!.kind == ApiReplyRefKind.photo
                  ? Icons.photo_outlined
                  : msg.reply!.kind == ApiReplyRefKind.voice
                  ? Icons.mic_none_rounded
                  : null,
            ),
      media: media,
      tail: widget.item.last,
      tick: m.tick(msg),
      reactions: reactions.isEmpty || inMenu
          ? null
          : OcReactions(items: reactions, onTap: m.canReact ? (k) => m.react(msg, k) : null, labelOf: m.reactionLabel),
      failed: m.failed(msg) ? '${m.t('app.didntSend')} · ${m.t('app.tapRetry')}' : null,
      flag: m.reportsOf(msg) > 0 && !inMenu ? m.t('app.reportedBy', {'n': m.reportsOf(msg)}) : null,
      onRetry: inMenu ? null : () => _failedMenu(context),
      onLongPress: inMenu ? null : () => _menu(context),
      onDoubleTap: inMenu || !m.canReact ? null : () => _reactWith('love'),
      semanticsLabel: inMenu ? null : '${mine ? m.t('chat.you') : m.author(msg)}, ${m.time(msg)}',
    );
  }

  /// "Didn't send · Tap to retry": Retry / Delete in the same menu as a long-press, next to the message
  Future<void> _failedMenu(BuildContext context) async {
    final m = widget.m, msg = widget.item.m;
    final box = _msgKey.currentContext?.findRenderObject();
    final from = box is RenderBox && box.hasSize && box.attached ? box.localToGlobal(Offset.zero) & box.size : null;
    if (from != null) setState(() => _lifted = true);
    final picked = await showOcMessageMenu(
      context,
      from: from,
      message: _bubble(context, inMenu: true),
      mine: true,
      reactions: const [],
      actions: m.failedActions,
      closeLabel: m.t('md.close'),
    );
    if (mounted && _lifted) setState(() => _lifted = false);
    await m.retry(msg, picked);
  }

  Future<void> _menu(BuildContext context) async {
    final m = widget.m, msg = widget.item.m;
    final actions = m.actions(msg);
    if (actions.isEmpty && !m.canReact) return;
    final box = _msgKey.currentContext?.findRenderObject();
    final from = box is RenderBox && box.hasSize && box.attached ? box.localToGlobal(Offset.zero) & box.size : null;
    if (from != null) setState(() => _lifted = true);
    final picked = await showOcMessageMenu(
      context,
      from: from,
      message: _bubble(context, inMenu: true),
      mine: m.mine(msg),
      reactions: m.canReact && !msg.id.startsWith('local-')
          ? [
              for (final r in m.reactionChoices(msg))
                OcMenuReaction(id: r.key, emoji: r.emoji, selected: r.mine, label: m.t('chat.reactAria', {'name': m.t('react.${r.key}')})),
            ]
          : const [],
      actions: actions,
      closeLabel: m.t('md.close'),
    );
    if (mounted && _lifted) setState(() => _lifted = false);
    if (picked == null) return;
    if (ChatService.reactionEmoji.containsKey(picked)) return _reactWith(picked);
    await m.act(msg, picked);
  }

  Widget _authorAvatar(ConversationViewModel m, ApiMessage msg) => OcAvatar(
        name: m.author(msg),
        gradient: m.chat.profiles[msg.by]?.gradient,
        photo: m.chat.profiles[msg.by]?.avatarUrl == null ? null : m.fileUrl(m.chat.profiles[msg.by]!.avatarUrl!),
        size: 30,
      );

  @override
  Widget build(BuildContext context) {
    final m = widget.m, msg = widget.item.m, mine = m.mine(msg);
    final showAvatar = m.showAuthor(msg);
    final canReply = m.gate == null && !msg.id.startsWith('local-');
    Widget row = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        if (showAvatar) ...[
          if (!widget.item.last)
            const SizedBox(width: 30)
          else if (m.canOpenAuthor(msg.by))
            OcPressable(onTap: () => m.openPerson(msg.by), label: m.author(msg), child: _authorAvatar(m, msg))
          else
            // (a group that keeps its members apart: just the picture, nothing to open)
            _authorAvatar(m, msg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Stack(
            clipBehavior: Clip.none,
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            children: [
          KeyedSubtree(
            key: _msgKey,
            child: Opacity(
              opacity: _lifted ? 0 : 1,
              child: m.hidden(msg)
                  ? OcSpoilerPill(label: m.t('app.shieldTap'), onTap: () => m.reveal(msg))
                  : msg.sticker != null
                  ? OcStickerMessage(
                      url: msg.sticker!.isEmpty ? '' : m.fileUrl(msg.sticker!),
                      mine: mine,
                      time: m.timeLabel(msg),
                      meta: m.tick(msg) == null ? null : OcTickIcon(m.tick(msg)!),
                      reactions: m.reactions(msg).isEmpty
                          ? null
                          : OcReactions(items: m.reactions(msg), onTap: m.canReact ? (k) => m.react(msg, k) : null, labelOf: m.reactionLabel),
                      onLongPress: () => _menu(context),
                      semanticsLabel: '${mine ? m.t('chat.you') : m.author(msg)}, ${m.t('chat.sticker')}, ${m.time(msg)}',
                    )
                  : _bubble(context),
            ),
          ),
          // (springs up over the bubble's near end)
          Positioned(
            top: -18,
            left: mine ? null : 36,
            right: mine ? 36 : null,
            child: OcReactionBurst(reaction: _burstKey, emoji: _burst, shot: _shots),
          ),
            ],
          ),
        ),
      ],
    );
    if (canReply) {
      row = GestureDetector(
        onHorizontalDragUpdate: (d) => setState(() => _dx = (_dx + d.delta.dx).clamp(0, 80)),
        onHorizontalDragEnd: (_) {
          if (_dx >= _trigger) m.reply(msg);
          setState(() => _dx = 0);
        },
        onHorizontalDragCancel: () => setState(() => _dx = 0),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            if (_dx > 8)
              Opacity(
                opacity: (_dx / _trigger).clamp(0, 1),
                child: Icon(Icons.reply_rounded, color: context.oc.action),
              ),
            AnimatedContainer(duration: _dx == 0 ? OcMotion.press : Duration.zero, transform: Matrix4.translationValues(_dx, 0, 0), child: row),
          ],
        ),
      );
    }
    // the message a quote was tapped for: lit for a moment
    final lit = m.flashId == msg.id;
    return Padding(
      padding: EdgeInsets.only(top: widget.item.first ? 6 : 2),
      child: AnimatedContainer(
        duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 450),
        decoration: BoxDecoration(color: lit ? context.oc.action.withValues(alpha: .14) : Colors.transparent, borderRadius: OcShapes.r(12)),
        child: _arrives ? OcPop(mine: mine, child: row) : row,
      ),
    );
  }
}

/// The header opens the person or group card; a room without one (lounge, match) is not a button (and not faded).
class _HeaderTap extends StatelessWidget {
  const _HeaderTap({required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => onTap == null
      ? KeyedSubtree(key: const Key('conversation-header'), child: child)
      : OcPressable(key: const Key('conversation-header'), onTap: onTap, scale: .98, child: child);
}
