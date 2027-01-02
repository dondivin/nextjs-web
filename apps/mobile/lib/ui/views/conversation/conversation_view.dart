import 'dart:async';
import 'dart:math';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:stacked/stacked.dart';

import '../../../utils/links.dart';
import '../../../constants/oc_features.dart';
import '../../../models/gif.dart';
import '../../../models/chat_room.dart';
import '../../../models/place.dart';
import '../../../models/poll.dart';
import '../../../services/e2ee_service.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_media_spots.dart';
import '../../common/oc_room_media.dart';
import '../../common/theme/oc_bubble_style.dart';
import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'conversation_items.dart';
import 'conversation_viewmodel.dart';
import '../emoji_tray/emoji_tray.dart';
import 'gif_tray.dart';

/// C1 Conversation: one screen for every kind of chat.
class ConversationView extends StackedView<ConversationViewModel> {
  const ConversationView({super.key, required this.roomId, this.fromMinute, this.searchFor, this.atMessage});

  final String roomId;

  /// opened from a message the search found: its words, and the message
  final String? searchFor, atMessage;

  /// J13: open the match room read back from this minute (catch-up "Jump to 58'")
  final int? fromMinute;

  // (the whole page is in the chat's look: its theme, else the app's)
  @override
  Widget builder(BuildContext context, ConversationViewModel m, Widget? child) => OcChatSkin(look: m.look, bars: true, child: Builder(builder: (context) => _page(context, m)));

  Widget _page(BuildContext context, ConversationViewModel m) {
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
                    ExcludeSemantics(child: OcAvatar(name: pic.name, gradient: pic.gradient, photo: pic.photo, online: pic.online, size: 40)),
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
                                  style: OcType.name.copyWith(color: p.ink),
                                ),
                              ),
                            ],
                          ),
                          // (it comes and goes softly: the name above it doesn't jump)
                          OcComing(
                            child: sub.text.isEmpty
                                ? null
                                : Align(
                                    alignment: Alignment.centerLeft,
                                    child: OcChange(
                                      value: sub.text,
                                      alignment: AlignmentDirectional.centerStart,
                                      child: Text(
                                        sub.text,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: OcType.tiny.copyWith(color: sub.accent ? p.action : p.inkSoft),
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!m.searching && (m.canCall || m.canCallGroup)) ...[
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

    // messages picked: how many, and ✕
    final pickedHeader = Padding(
      padding: const EdgeInsets.fromLTRB(OcSpace.xs, OcSpace.xs, OcSpace.m, OcSpace.xs),
      child: Row(
        children: [
          OcIconButton(key: const Key('select-close'), bare: true, icon: Icons.close_rounded, label: m.t('md.close'), onTap: m.stopPicking),
          const SizedBox(width: OcSpace.xs),
          Expanded(
            child: Semantics(
              header: true,
              liveRegion: true,
              child: Text(m.t('app.selectedN', {'n': m.picked.length}), style: OcType.name.copyWith(color: p.ink)),
            ),
          ),
        ],
      ),
    );

    final match = r?.match;
    Widget body;
    if (r == null) {
      body = Center(
        // (little room: the keyboard, a poll, big text)
        child: SingleChildScrollView(child: _onCard(OcEmptyState(icon: Icons.lock_outline_rounded, title: m.t('chat.roomUnavailable')))),
      );
    } else if (r.group != null && !r.group!.canRead) {
      body = Center(
        // (little room: the keyboard, a poll, big text)
        child: SingleChildScrollView(child: _onCard(OcEmptyState(icon: Icons.lock_outline_rounded, title: m.roomText(r.group!.kind, 'groups.lockedTitle'), text: r.group!.description.isNotEmpty ? r.group!.description : m.roomText(r.group!.kind, 'groups.lockedBody')))),
      );
    } else if (m.empty) {
      body = Center(
        // (little room: the keyboard, a poll, big text)
        child: SingleChildScrollView(child: _onCard(OcEmptyState(icon: m.room?.channel == true ? Icons.campaign_outlined : Icons.waving_hand_outlined, title: m.emptyText.title, text: m.emptyText.body))),
      );
    } else {
      body = _Messages(m: m, items: items);
    }

    final Widget bottom = m.picking
        ? OcSelectBar(
            actions: [
              OcSelectAction(id: 'delete', label: m.t('app.delete'), icon: Icons.delete_outline_rounded, onTap: m.deletePicked, danger: true),
              OcSelectAction(id: 'copy', label: m.t('chat.copy'), icon: Icons.copy_rounded, onTap: m.canCopyPicked ? m.copyPicked : null),
              OcSelectAction(id: 'forward', label: m.t('app.forward'), icon: Icons.shortcut_rounded, onTap: m.canForwardPicked ? m.forwardPicked : null),
            ],
          )
        : m.searching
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
                      padding: const EdgeInsetsDirectional.only(start: OcSpace.s),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 80),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(m.searchCount, style: OcType.meta.copyWith(color: context.oc.inkSoft))),
                      ),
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
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: OcSpace.s), minimumSize: const Size(44, 44)),
                    child: Text(
                      m.t('app.done'),
                      style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: context.oc.action),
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
            onAttach: m.canAttach || m.canPoll ? m.attach : null,
            attachLabel: m.t('chat.attachAria'),
            maxLength: m.maxLength,
            slowLeft: m.slowLeft,
            onStickers: m.canEmoji ? m.toggleStickers : null,
            stickersLabel: m.t(m.canGif ? 'app.stickersGifs' : m.canSticker ? 'app.emojiStickers' : 'emoji.label'),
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
                    playLabel: m.t('voice.play'),
                    pauseLabel: m.t('voice.pause'),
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
            above: [
              !m.hasBar
                  ? null
                  : OcComposerTop(
                      key: const Key('reply-bar'),
                      onCancel: m.cancelReply,
                      cancelLabel: m.t('chat.cancelReply'),
                      label: m.replyLabel,
                      child: OcReplyQuote(
                        name: m.replyTitle,
                        text: m.replyLook.text,
                        icon: m.editing != null ? Icons.edit_outlined : m.replyLook.icon,
                        image: m.replyLook.image,
                        thumb: m.replyLook.thumb,
                      ),
                    ),
              if (m.link case final l?)
                OcComposerTop(
                  key: const Key('link-bar'),
                  onCancel: m.removeLink,
                  cancelLabel: m.t('app.removePreview'),
                  child: OcLinkCard(compact: true, title: m.linkTitle(l), text: l.desc, site: m.linkSite(l), image: l.image, width: l.w, height: l.h),
                )
              else if (m.linkLooking case final site?)
                OcComposerTop(
                  key: const Key('link-looking'),
                  onCancel: m.removeLink,
                  cancelLabel: m.t('app.removePreview'),
                  child: OcLinkCard(compact: true, loading: true, title: m.t('link.looking'), site: site),
                )
              else
                null,
            ],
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
    final screen = MediaQuery.sizeOf(context).height, keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final edges = MediaQuery.viewPaddingOf(context);
    if (keyboard > 200 && m.focus.hasFocus) ConversationViewModel.keyboardHeight = keyboard;
    // the tray is as high as the keyboard it replaces; with the keyboard up too (searching in it, or while one takes the
    // other's place) it gets what is left under the chat's header
    final tray = (ConversationViewModel.keyboardHeight - edges.bottom).clamp(260.0, max(260.0, min(360.0, screen * .45))).toDouble(), room = screen - keyboard - edges.top - 110;
    final double? trayOver = keyboard == 0
        ? null
        : m.gifSearching
        ? room.clamp(150.0, 300.0)
        : m.emojiSearching
        ? EmojiTray.row(context)
        : null;
    final Widget? belowComposer = m.stickersOpen && m.canEmoji && !m.picking
        ? ColoredBox(
            key: const Key('tray'),
            color: context.oc.card,
            child: Align(
              alignment: Alignment.topCenter,
              child: OcStickerPanel(
                tab: m.trayTab,
                onTab: m.pickStickerTab,
                recent: m.chat.recentStickers,
                team: m.teamStickers,
                mine: m.myStickers,
                onPick: m.sendSticker,
                fileUrl: m.fileUrl,
                emoji: EmojiTray(onPick: m.insertEmoji, onDelete: m.deleteBack, onSearching: m.searchingEmoji),
                gifs: GifTray(onPick: m.sendGif, onSearching: m.searchingGifs),
                height: trayOver ?? tray,
                bare: m.gifSearching || m.emojiSearching,
                labels: {
                  for (final (tab, name) in const [
                    (OcStickerTab.emoji, 'emoji.label'),
                    (OcStickerTab.gif, 'gif.label'),
                    (OcStickerTab.recent, 'app.stickers.recent'),
                    (OcStickerTab.team, 'app.stickers.team'),
                    (OcStickerTab.mine, 'app.stickers.mine'),
                  ])
                    if (m.hasTrayTab(tab)) tab: m.t(name),
                },
                emptyLabel: m.t(m.stickerTab == OcStickerTab.mine ? 'app.stickers.noneMine' : 'app.stickers.none'),
              ),
            ),
          )
        : null;
    final pinned = m.pinned;
    // (searching in the tray: only the chat's header, a bit of the chat and what is found fit over the keyboard)
    final trayed = (m.gifSearching || m.emojiSearching) && belowComposer != null;
    final page = Scaffold(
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
                  SafeArea(bottom: false, child: m.picking ? pickedHeader : header),
                if (match != null && m.travelMin == null && !trayed)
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
                // (what comes over the chat slides in and makes its own room)
                OcSwap(
                  from: const Offset(0, -.5),
                  child: switch (m.liveCall) {
                    final call? when m.travelMin == null && !trayed => OcLiveCallBar(
                        key: const Key('live-call'),
                        video: call.kind == ApiMessageCallKind.video,
                        title: m.t('gcall.on'),
                        people: m.livePeople(call),
                        join: m.t('gcall.join'),
                        onJoin: m.joinCall,
                      ),
                    _ => null,
                  },
                ),
                OcSwap(
                  from: const Offset(0, -.5),
                  child: pinned.isNotEmpty && m.travelMin == null && r != null && !trayed
                      ? OcPinnedBar(
                          key: const Key('pinned-bar'),
                          title: m.pinTitle,
                          text: m.chat.messagePreview(pinned[m.pinAt]),
                          at: m.pinAt,
                          count: pinned.length,
                          onTap: m.openPinned,
                        )
                      : null,
                ),
                Expanded(child: OcWallpaperView(picture: m.wallPicture, steady: true, child: body)),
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
                              tags: OcTag.answers(m.badges(id)),
                              onTap: () => m.pickMention(id),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (m.showPoll && !m.searching && m.travelMin == null && !trayed)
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
                if (m.shield && !trayed)
                  OcSystemNote(m.t('app.shieldNotice')),
                OcSwap(
                  child: m.note == null || (trayed && !m.gifSearching)
                      ? null
                      : Padding(
                          key: ValueKey(m.note),
                          padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.xs, OcSpace.m, OcSpace.xs),
                          child: OcNoteLine(m.note!, bubble: true, onClose: m.unsay, closeLabel: m.t('md.close')),
                        ),
                ),
                OcTrayHost(
                  bar: bottom,
                  tray: belowComposer,
                  height: tray + edges.bottom,
                  keyboard: keyboard,
                  edge: edges.bottom,
                  over: belowComposer == null ? null : trayOver,
                  hideBar: m.gifSearching && belowComposer != null,
                  typing: m.focus.hasFocus,
                ),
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
                closeLabel: m.roomText(m.room?.group?.kind, 'app.backToRoom'),
              ),
            ),
        ],
      ),
    );
    // (back leaves the selection first, then the chat)
    return PopScope(
      canPop: !m.picking,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) m.stopPicking();
      },
      child: OcPageNotes(say: m.say, child: page),
    );
  }

  @override
  ConversationViewModel viewModelBuilder(BuildContext context) => ConversationViewModel(roomId: roomId, fromMinute: fromMinute, searchFor: searchFor, atMessage: atMessage);

  @override
  void onViewModelReady(ConversationViewModel viewModel) => viewModel.open();
}

/// the words of an empty chat, on a card when there is a wallpaper
Widget _onCard(Widget w) => Builder(builder: (context) => OcOnWall.of(context) ? Padding(padding: const EdgeInsets.all(OcSpace.l), child: OcOnWall.plate(context, w, padding: EdgeInsets.zero, radius: 22)) : w);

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
  int _jumps = 0, _follows = 0;

  /// on the way to a message far up: the list is not shown running past
  bool _seeking = false;

  /// Scroll until the row of [id] is built, then bring it to the middle. Older messages are further up the list.
  Future<void> _jumpTo(String id) async {
    try {
      await _seek(id);
    } finally {
      if (mounted && _seeking) setState(() => _seeking = false);
    }
  }

  /// The viewer over this page is at the message [id]: the list goes there, up or down, without showing off (so that closing is
  /// at that message). One already in full view stays where it is.
  Future<void> _follow(String id) async {
    final turn = _follows;
    int? at(bool Function(ApiMessage m) test) {
      final i = widget.items.indexWhere((x) => x is OcMessageItem && test(x.m));
      return i < 0 ? null : i;
    }

    for (var step = 0; step < 200 && mounted && turn == _follows && _scroll.hasClients; step++) {
      final p = _scroll.position, row = _rows[id];
      if (row != null && row.mounted) {
        final box = row.findRenderObject();
        if (box == null || !box.attached) return;
        final port = RenderAbstractViewport.of(box);
        final start = port.getOffsetToReveal(box, 0).offset, end = port.getOffsetToReveal(box, 1).offset;
        final low = math.min(start, end), high = math.max(start, end);
        // (between the two, all of it is on screen; a taller one than the screen shows its middle)
        if (box.paintBounds.height > p.viewportDimension || p.pixels < low || p.pixels > high) {
          _scroll.jumpTo(port.getOffsetToReveal(box, .5).offset.clamp(p.minScrollExtent, p.maxScrollExtent));
        }
        return;
      }
      final to = at((m) => m.id == id), from = at((m) => _rows[m.id]?.mounted ?? false);
      if (to == null || from == null) return;
      // (further on in the list is further from its start; the list of a chat starts at the newest)
      final up = (to > from) == widget.m.readingDown;
      final next = (p.pixels + p.viewportDimension * (up ? .8 : -.8)).clamp(p.minScrollExtent, p.maxScrollExtent);
      if (next == p.pixels) return;
      _scroll.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  Future<void> _seek(String id) async {
    for (var step = 0; step < 60 && mounted; step++) {
      final row = _rows[id];
      if (row != null && row.mounted) {
        // (near: the list slides there; far: it is there already when it shows again)
        await Scrollable.ensureVisible(row, alignment: .4, duration: _seeking ? Duration.zero : row.motion(OcMotion.sheet), curve: OcMotion.curve);
        return;
      }
      if (!_scroll.hasClients) return;
      final p = _scroll.position, next = (p.pixels + p.viewportDimension * .8).clamp(p.minScrollExtent, p.maxScrollExtent);
      if (next == p.pixels) return;
      if (!_seeking) setState(() => _seeking = true);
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

  void _toBottom() {
    if (context.reduceMotion) return _scroll.jumpTo(0);
    // (from far up only the last part slides: hundreds of messages don't race past)
    final page = _scroll.position.viewportDimension;
    if (_scroll.offset > page * 2) _scroll.jumpTo(page * 1.5);
    unawaited(_scroll.animateTo(0, duration: OcMotion.sheet, curve: OcMotion.curve));
  }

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
    if (m.follows != _follows) {
      _follows = m.follows;
      final id = m.followId;
      if (id != null) WidgetsBinding.instance.addPostFrameCallback((_) => _follow(id));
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
      indexOf[key] = travel ? n : items.length - n;
      if (_known.add(key) && now - it.m.ts < 8000) _fresh.add(key);
    }
    if (_fresh.isNotEmpty) {
      final fresh = _fresh.toList();
      WidgetsBinding.instance.addPostFrameCallback((_) => _fresh.removeAll(fresh));
    }
    return Stack(
      children: [
        AnimatedOpacity(
          opacity: _seeking ? 0 : 1,
          duration: _seeking ? Duration.zero : context.motion(OcMotion.swap),
          child: ListView.builder(
          controller: _scroll,
          reverse: !travel,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          findChildIndexCallback: (key) => key is ValueKey<String> ? indexOf[key.value] : null,
          padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, OcSpace.s),
          // (the first place is for who is writing: it opens and closes)
          itemCount: items.length + (travel ? 0 : 1),
          itemBuilder: (context, i) {
            if (!travel && i == 0) return OcSwap(child: showTyping ? OcTypingRow(m.subtitle.text) : null);
            final item = travel ? items[i] : items[items.length - i];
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
        ),
        Positioned(
          right: OcSpace.l,
          bottom: OcSpace.l,
          child: OcSwap.grow(
            resize: false,
            child: !_away || travel ? null : OcPressable(
              key: const Key('to-bottom'),
              onTap: _toBottom,
              label: newCount > 0 ? '${m.t('app.newCount', {'n': newCount})}, ${m.t('chat.jumpAria')}' : m.t('chat.jumpAria'),
              child: OcSurface(
                kind: OcSurfaceKind.sheet,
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
        _burst = ChatService.emojiOf(key);
        _burstKey = key;
        _shots++;
      });
    }
    await m.react(msg, key);
  }

  _MessagesState? _list;

  @override
  void didUpdateWidget(_MessageRow old) {
    super.didUpdateWidget(old);
    final before = old.item.m.id, now = widget.item.m.id;
    if (before == now) return;
    // (mine arrived: it has the server's id now)
    if (_list?._rows[before] == context) _list?._rows.remove(before);
    _list?._rows[now] = context;
  }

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

  Widget _quote(ConversationViewModel m, ApiMessage msg, bool mine, bool inMenu) {
    final look = m.quoteOf(msg);
    return OcReplyQuote(
      name: m.quoteName(msg)!,
      text: look.text,
      mine: mine,
      icon: look.icon,
      image: look.image,
      thumb: look.thumb,
      onTap: inMenu ? null : () => m.openQuote(msg),
    );
  }

  Widget _bubble(BuildContext context, {bool inMenu = false}) {
    final m = widget.m, msg = widget.item.m, mine = m.mine(msg);
    final unopened = m.unopened(msg);
    final locked = m.lockedText(msg), poll = OcPoll.of(msg), place = OcPlace.of(msg), gif = OcGif.of(msg);
    Widget? media, foot;
    VoidCallback? whole;   // a card: a tap anywhere on the bubble
    final moving = inMenu || m.picking ? null : m.moving(msg);
    final named = widget.item.first && (_lines(context) || m.showAuthor(msg));
    // a photo or a video: the viewer grows out of it and comes back into it, cut as the bubble cuts it
    Widget spot(Widget child) {
      final style = OcBubbleStyle(shape: context.ocLook.shape, mine: mine, first: widget.item.first, last: widget.item.last);
      final under = named || msg.fwd == true || msg.reply != null || msg.story != null;
      final bare = gif != null || m.shownText(msg).isEmpty && msg.preview == null;
      return OcMediaSpot(
        spots: m.spots,
        id: OcRoomMedia.spotOf(msg),
        corners: style.picture(above: under, below: !bare),
        child: child,
      );
    }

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
    } else if (poll != null) {
      final live = !inMenu && !m.picking;
      media = Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: OcPollCard(
          key: Key('poll-${msg.id}'),
          question: msg.text,
          hint: m.pollHint(poll),
          rows: m.pollRows(poll),
          people: poll.people,
          multi: poll.multi,
          mine: mine,
          onPick: live && m.canVote(msg) ? (i) => m.votePoll(msg, poll, i) : null,
        ),
      );
      foot = OcBubbleAction(key: const Key('poll-votes'), label: m.pollVotes(poll), mine: mine, onTap: live && poll.people > 0 ? () => m.openVotes(msg) : null);
    } else if (place != null) {
      final open = inMenu || m.picking ? null : () => m.openPlace(msg, place);
      whole = open;
      media = OcPlaceCard(key: Key('place-${msg.id}'), place: place, source: m.maps, label: m.t('place.label'), mine: mine, onTap: open);
    } else if (gif != null) {
      media = OcGifView(
        key: Key('gif-${msg.id}'),
        gif: gif,
        at: m.shown(msg),
        label: m.t('gif.label'),
        openLabel: m.t('chat.viewImage'),
        onTap: inMenu || m.picking ? null : () => m.openMedia(msg),
        load: m.waits(msg) ? () => m.download(msg) : null,
        loadLabel: m.t('app.data.tapToLoad'),
        moving: moving,
      );
      if (!inMenu) media = spot(media);
    } else if (msg.contact != null) {
      final who = m.contactOf(msg), open = inMenu || m.picking ? null : () => m.openContact(msg);
      whole = open;
      media = Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 0), child: OcContactCard(key: Key('contact-${msg.id}'), name: who.name, handle: who.handle, gradient: who.gradient, photo: who.photo, mine: mine, onTap: open));
      foot = OcBubbleAction(key: const Key('contact-open'), label: m.t('contact.view'), mine: mine, onTap: open);
    } else if (msg.invite != null) {
      final i = m.inviteOf(msg), still = inMenu || m.picking;
      whole = still ? null : i.open;
      media = Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 0), child: OcInviteCard(key: Key('invite-${msg.id}'), name: i.name, lines: i.lines, gradient: i.gradient, photo: i.photo, mine: mine, onTap: whole));
      foot = OcBubbleAction(key: Key('invite-do-${msg.id}'), label: i.action, mine: mine, onTap: still || m.isBusy ? null : i.tap);
    } else if (msg.once != null) {
      media = Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: OcOnceLine(key: Key('once-${msg.id}'), text: m.onceText(msg), ready: m.onceReady(msg), done: m.onceDone(msg), mine: mine, moving: moving, onTap: inMenu || m.picking || !m.onceReady(msg) ? null : () => m.openOnce(msg)),
      );
    } else if (msg.image != null) {
      final at = m.shown(msg), here = m.here(msg), own = m.chat.ownPhoto(msg);
      media = OcPhotoView(
        at: at,
        tapToLoad: m.waits(msg) ? m.waitsText(msg) : null,
        moving: moving,
        thumb: own ?? msg.image!.thumb,
        width: msg.image!.w,
        height: msg.image!.h,
        label: m.t('chat.viewImage'),
        onTap: inMenu ? null : () => here ? m.openMedia(msg) : m.download(msg),
      );
      if (!inMenu) media = spot(media);
    } else if (msg.video != null) {
      m.shown(msg);
      final here = m.here(msg);
      media = OcVideoView(
        waits: m.waits(msg),
        frame: m.videoFrame(msg),
        thumb: msg.video!.thumb,
        width: msg.video!.w,
        height: msg.video!.h,
        length: OcFormat.duration(msg.video!.dur),
        size: msg.video!.size == null ? null : OcFormat.size(msg.video!.size!),
        label: '${m.t('chat.video')} ${OcFormat.duration(msg.video!.dur)}',
        moving: moving,
        onTap: inMenu || msg.video!.url.isEmpty ? null : () => here ? m.openMedia(msg) : m.download(msg),
      );
      if (!inMenu) media = spot(media);
    } else if (msg.doc != null) {
      m.shown(msg);
      final ext = msg.doc!.name.contains('.') ? msg.doc!.name.split('.').last.toUpperCase() : m.t('chat.document');
      media = Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: OcDocView(
          name: msg.doc!.name,
          detail: msg.doc!.size == null ? ext : '$ext · ${OcFormat.size(msg.doc!.size!)}',
          mime: msg.doc!.mime,
          mine: mine,
          waits: m.waits(msg),
          label: '${m.t('chat.document')} ${msg.doc!.name}',
          moving: moving,
          onTap: inMenu || msg.doc!.url.isEmpty ? null : () => m.openDocument(msg),
        ),
      );
    } else if (msg.voice != null) {
      m.shown(msg);
      final words = m.voiceWords(msg), act = m.voiceAction(msg);
      media = Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: OcVoiceWords(
          text: words,
          problem: m.voiceProblem(msg),
          mine: mine,
          voice: OcVoiceView(
          width: OcVoiceWords.width,
          playLabel: m.t('voice.play'),
          pauseLabel: m.t('voice.pause'),
          peaks: msg.voice!.peaks,
          length: OcFormat.duration(msg.voice!.dur),
          mine: mine,
          onPlay: () => m.playVoice(msg),
          waits: m.waits(msg),
          downloadLabel: m.t('app.data.tapToLoad'),
          playing: m.isPlaying(msg),
          position: inMenu ? null : m.voicePosition(msg),
          seconds: msg.voice!.dur,
          onSeek: inMenu ? null : (f) => m.seekVoice(msg, f),
          speed: inMenu ? null : m.voiceSpeed(msg),
          moving: moving,
          speedLabel: m.t('app.voiceSpeed'),
          onSpeed: m.nextVoiceSpeed,
          label: '${m.t('chat.voice')} ${OcFormat.duration(msg.voice!.dur)}',
        )),
      );
      if (act != null) foot = OcBubbleAction(key: Key('voice-text-${msg.id}'), label: act.label, mine: mine, onTap: inMenu || m.picking ? null : act.tap);
    }
    if (!inMenu) m.autoTranslate(msg);
    final reactions = m.reactions(msg), tr = m.translation(msg);
    final picture = locked == null && msg.once == null && (msg.image != null || msg.video != null || gif != null);
    final bubble = OcJustShown(on: inMenu || m.picking, child: OcBubble(
      mine: mine,
      text: (foot == null || msg.voice != null) && gif == null && place == null ? m.shownText(msg) : '',   // (the card says it)
      quiet: unopened == null ? null : unopened == OcUnopened.never ? Icons.lock_outline_rounded : Icons.schedule_rounded,
      mute: unopened == OcUnopened.opening,
      note: tr == null ? null : OcBubbleNote(key: Key('tr-${msg.id}'), text: tr.text, action: tr.action, onAction: inMenu || m.picking ? null : tr.tap),
      mentions: m.mentionNames,
      highlight: m.searching ? m.searchQuery : null,
      focused: !inMenu && m.searchHit?.id == msg.id,
      time: m.timeLabel(msg),
      author: named ? (mine ? m.t('chat.you') : m.author(msg)) : null,
      authorColor: m.authorColor(msg),
      tags: [if (m.staffBadge(msg)) OcTag(m.t('chat.partnerTag')), ...OcTag.answers(m.badges(msg.by))],
      forwarded: msg.fwd == true ? m.t('fwd.label') : null,
      quote: msg.reply == null
          ? (msg.story == null
              ? null
              : OcReplyQuote(
                  name: m.storyQuoteName(msg),
                  text: m.storyQuoteText(msg),
                  mine: mine,
                  thumb: msg.story!.thumb,
                  icon: msg.story!.kind == ApiMessageStoryKind.photo
                      ? Icons.photo_outlined
                      : msg.story!.kind == ApiMessageStoryKind.video
                      ? Icons.videocam_outlined
                      : Icons.text_fields_rounded,
                ))
          : _quote(m, msg, mine, inMenu),
      media: media,
      wide: picture || (locked == null && place != null && m.maps != null),
      picture: picture,
      foot: foot,
      // (only for a link that is in the text: a card can't pretend to be another page)
      link: msg.preview == null || locked != null || !OcLinks.holds(msg.text, msg.preview!.url)
          ? null
          : OcLinkCard(
              title: m.linkTitle(msg.preview!),
              text: msg.preview!.desc,
              site: m.linkSite(msg.preview!),
              image: msg.preview!.image,
              width: msg.preview!.w,
              height: msg.preview!.h,
              mine: mine,
              onTap: inMenu ? null : () => m.openLink(msg),
            ),
      onLink: inMenu || m.picking ? null : m.openUrl,
      pinned: msg.pin != null,
      saved: m.chat.isSaved(msg.id),
      first: widget.item.first,
      last: widget.item.last,
      tick: m.tick(msg),
      reactions: reactions.isEmpty || inMenu
          ? null
          : OcReactions(items: reactions, onTap: m.canReact ? (k) => m.react(msg, k) : null, labelOf: m.reactionLabel, othersLabel: m.otherReactions),
      failed: m.failed(msg) ? m.failedText(msg) : null,
      flag: m.reportsOf(msg) > 0 && !inMenu ? m.t('app.reportedBy', {'n': m.reportsOf(msg)}) : null,
      onRetry: inMenu ? null : () => _failedMenu(context),
      onTap: whole,
      onLongPress: inMenu ? null : () => _menu(context),
      // (an invitation opens at the first tap, without waiting for a second one)
      onDoubleTap: inMenu || !_reacts || msg.invite != null ? null : () => _reactWith('love'),
      semanticsLabel: inMenu ? null : [mine ? m.t('chat.you') : m.author(msg), if (named) ...m.badges(msg.by), m.time(msg)].join(', '),
    ));
    // (lifted over the screen, a line needs something behind its words)
    return inMenu && _lines(context) ? OcOnWall(on: true, child: bubble) : bubble;
  }

  /// (nothing to react to in a message that can't be read here)
  bool get _reacts => widget.m.canReact && widget.m.unopened(widget.item.m) == null;

  /// messages are lines under each other: all on the same side, everybody with a picture and a name, me too
  bool _lines(BuildContext context) => context.ocLook.shape == OcBubbleShape.lines;

  /// "Didn't send · Tap to retry": Retry / Delete in the same menu as a long-press, next to the message
  Future<void> _failedMenu(BuildContext context) async {
    final m = widget.m, msg = widget.item.m;
    final from = ocPlaceOf(_msgKey.currentContext);
    if (from != null) setState(() => _lifted = true);
    final picked = await showOcMessageMenu(
      context,
      from: from,
      message: _bubble(context, inMenu: true),
      mine: !_lines(context),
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
    if (actions.isEmpty && !_reacts) return;
    final from = ocPlaceOf(_msgKey.currentContext);
    if (from != null) setState(() => _lifted = true);
    final choices = _reacts && !msg.id.startsWith('local-') ? m.reactionChoices(msg) : const <({String key, String emoji, bool mine})>[];
    final picked = await showOcMessageMenu(
      context,
      from: from,
      message: _bubble(context, inMenu: true),
      mine: m.mine(msg) && !_lines(context),
      reactions: [for (final r in choices) OcMenuReaction(id: r.key, emoji: r.emoji, selected: r.mine, label: m.t('chat.reactAria', {'name': m.reactionName(r.key)}))],
      moreLabel: choices.isEmpty ? null : m.t('react.more'),
      actions: actions,
      closeLabel: m.t('md.close'),
    );
    if (mounted && _lifted) setState(() => _lifted = false);
    if (picked == null) return;
    if (choices.any((r) => r.key == picked)) return _reactWith(picked);
    if (picked == ocMoreReactions) {
      if (!context.mounted) return;
      final emoji = await showEmojiSheet(context, closeLabel: m.t('md.close'));
      if (emoji != null && mounted) await _reactWith(ChatService.reactionKey(emoji));
      return;
    }
    await m.act(msg, picked);
  }

  Widget _authorAvatar(ConversationViewModel m, ApiMessage msg) => OcAvatar(
        name: m.mine(msg) ? m.chat.profiles[msg.by]?.name ?? m.author(msg) : m.author(msg),   // (my initials, not those of "You")
        gradient: m.chat.profiles[msg.by]?.gradient,
        photo: m.chat.profiles[msg.by]?.avatarUrl == null ? null : m.fileUrl(m.chat.profiles[msg.by]!.avatarUrl!),
        size: 30,
      );

  @override
  Widget build(BuildContext context) {
    final m = widget.m, msg = widget.item.m, mine = m.mine(msg);
    final lines = _lines(context), end = mine && !lines;
    final showAvatar = lines || m.showAuthor(msg);
    final canReply = m.gate == null && m.unopened(msg) == null && !msg.id.startsWith('local-');
    Widget row = Row(
      crossAxisAlignment: lines ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisAlignment: end ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        if (showAvatar) ...[
          if (lines ? !widget.item.first : !widget.item.last)
            const SizedBox(width: 30)
          else if (m.canOpenAuthor(msg.by))
            OcPressable(onTap: () => m.openPerson(msg.by), label: m.author(msg), child: _authorAvatar(m, msg))
          else
            // (a group that keeps its members apart: just the picture, nothing to open)
            _authorAvatar(m, msg),
          SizedBox(width: OcBubbleStyle.besideFace(context.ocLook.shape)),
        ],
        Flexible(
          child: Stack(
            clipBehavior: Clip.none,
            alignment: end ? Alignment.centerRight : Alignment.centerLeft,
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
                      mine: end,
                      time: m.timeLabel(msg),
                      meta: m.tick(msg) == null ? null : OcTickIcon(m.tick(msg)!),
                      reactions: m.reactions(msg).isEmpty
                          ? null
                          : OcReactions(items: m.reactions(msg), onTap: m.canReact ? (k) => m.react(msg, k) : null, labelOf: m.reactionLabel, othersLabel: m.otherReactions),
                      onLongPress: () => _menu(context),
                      semanticsLabel: '${mine ? m.t('chat.you') : m.author(msg)}, ${m.t('chat.sticker')}, ${m.time(msg)}',
                    )
                  : _bubble(context),
            ),
          ),
          // (springs up over the bubble's near end)
          Positioned(
            top: -18,
            left: end ? null : 36,
            right: end ? 36 : null,
            child: OcReactionBurst(reaction: _burstKey, emoji: _burst, shot: _shots),
          ),
            ],
          ),
        ),
      ],
    );
    if (canReply && !m.picking) {
      row = GestureDetector(
        onHorizontalDragUpdate: (d) => setState(() => _dx = (_dx + d.delta.dx).clamp(0, 80)),
        onHorizontalDragEnd: (_) {
          if (_dx >= _trigger) m.reply(msg);
          setState(() => _dx = 0);
        },
        onHorizontalDragCancel: () => setState(() => _dx = 0),
        // (let go: the message and the arrow go back together)
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _dx),
          duration: _dx == 0 ? context.motion(OcMotion.pop) : Duration.zero,
          curve: OcMotion.curve,
          child: row,
          builder: (context, moved, inner) => Stack(
          alignment: Alignment.centerLeft,
          children: [
            if (moved > 8)
              Opacity(
                opacity: (moved / _trigger).clamp(0, 1),
                child: Icon(Icons.reply_rounded, color: context.oc.action),
              ),
            Transform.translate(offset: Offset(moved, 0), child: inner),
          ],
          ),
        ),
      );
    }
    // picking several: the whole row is the button, with its mark at the start
    if (m.picking) {
      final on = m.picked.contains(msg.id), can = m.canPick(msg);
      row = Semantics(
        button: can,
        checked: on,
        child: GestureDetector(
          key: Key('pick-${msg.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: can ? () => m.pick(msg) : null,
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: can
                    ? Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OcMark(on),
                      )
                    : null,
              ),
              Expanded(child: AbsorbPointer(child: row)),
            ],
          ),
        ),
      );
    }
    // the message a quote was tapped for: lit for a moment
    final lit = m.flashId == msg.id || (m.picking && m.picked.contains(msg.id));
    final placed = Padding(
      padding: EdgeInsets.only(top: widget.item.first ? (lines ? 12 : 6) : (lines ? 0 : 2)),
      child: AnimatedContainer(
        duration: context.motion(OcMotion.fade),
        decoration: BoxDecoration(color: lit ? context.oc.action.withValues(alpha: .14) : Colors.transparent, borderRadius: OcShapes.r(12)),
        child: row,
      ),
    );
    return _arrives ? OcPop(mine: end, child: placed) : placed;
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
