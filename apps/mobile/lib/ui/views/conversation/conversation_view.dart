import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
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
  const ConversationView({super.key, required this.roomId, this.fromMinute});

  final String roomId;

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
                              if (r?.kind == OcRoomKind.support) ...[const SizedBox(width: 6), OcTag(m.t('chat.partnerTag'))],
                              if (r?.channel ?? false) ...[const SizedBox(width: 6), OcTag(m.t('groups.channelTag'))],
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
          if (m.canTravel)
            OcIconButton(key: const Key('travel-start'), icon: Icons.history_rounded, label: m.t('app.travel'), onTap: m.startTravel),
          if (m.canShield)
            OcIconButton(
              key: const Key('spoiler-shield'),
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
        child: OcEmptyState(icon: Icons.waving_hand_outlined, title: m.emptyText.title, text: m.emptyText.body),
      );
    } else {
      body = _Messages(m: m, items: items);
    }

    final Widget bottom = m.gate == null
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
            top: !m.hasBar ? null : OcReplyBar(title: m.replyTitle, text: m.replyLine, onCancel: m.cancelReply, cancelLabel: m.t('chat.cancelReply'), icon: m.editing != null ? Icons.edit_outlined : null),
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: Stack(children: [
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
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final id in m.mentionPeople)
                      OcListRow(
                        leading: OcAvatar(name: m.chat.nameOf(id), gradient: m.chat.personPicture(id).gradient, photo: m.chat.personPicture(id).photo, size: 36),
                        title: m.chat.nameOf(id),
                        onTap: () => m.pickMention(id),
                      ),
                  ]),
                ),
              ),
            if (m.shield)
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.xs, OcSpace.m, OcSpace.s),
                child: OcNotice(text: m.t('app.shieldNotice'), kind: OcNoticeKind.info, icon: Icons.shield_outlined),
              ),
            bottom,
          ],
        ),
      ),
        if (goal != null && goalTeam != null)
          Positioned.fill(
            child: OcGoalMoment(
              key: const Key('goal-moment'),
              team: goalTeam,
              teamLogo: goalTeam == match?.home ? match?.hl : goalTeam == match?.away ? match?.al : null,
              title: m.t('app.goal'),
              who: m.goalWho,
              line: m.goalLine,
              reactions: m.canReact ? m.goalReactions : const [],
              onReact: m.reactToGoal,
              onClose: m.closeGoal,
              closeLabel: m.t('app.backToRoom'),
            ),
          ),
      ]),
    );
  }

  @override
  ConversationViewModel viewModelBuilder(BuildContext context) => ConversationViewModel(roomId: roomId, fromMinute: fromMinute);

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

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final away = _scroll.offset > 400;
      if (away != _away) {
        setState(() {
          _away = away;
          _countAway = widget.items.length;
        });
      }
      if (widget.m.travelMin == null && _scroll.position.extentAfter < 300) widget.m.loadOlder();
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
    final travel = m.travelMin != null;   // (J13: read from that minute down)
    final showTyping = !travel && typers.isNotEmpty && !(m.room?.isPerson ?? true);
    final newCount = _away ? (items.length - _countAway).clamp(0, 999) : 0;
    return Stack(
      children: [
        ListView.builder(
          controller: _scroll,
          reverse: !travel,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                loading
                    ? const Padding(
                        padding: EdgeInsets.all(OcSpace.m),
                        child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
                      )
                    : OcSystemNote(m.startText),
              OcEventItem(m: final msg) when m.hidden(msg) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Center(child: OcSpoilerPill(label: m.t('app.shieldTap'), onTap: () => m.reveal(msg))),
              ),
              OcEventItem(m: final msg) => OcEventRow(
                kind: m.eventKind(msg.ev!),
                minute: OcFormat.minute(msg.ev!.min, msg.ev!.x),
                title: m.eventTitle(msg.ev!),
                detail: m.eventDetail(msg.ev!),
                off: msg.ev!.off == true,
              ),
              OcMessageItem() => _MessageRow(m: m, item: item),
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
  const _MessageRow({required this.m, required this.item});
  final ConversationViewModel m;
  final OcMessageItem item;

  @override
  State<_MessageRow> createState() => _MessageRowState();
}

class _MessageRowState extends State<_MessageRow> {
  double _dx = 0;
  static const _trigger = 56.0;

  Widget _bubble(BuildContext context, {bool inMenu = false}) {
    final m = widget.m, msg = widget.item.m, mine = m.mine(msg);
    final locked = m.lockedText(msg);
    Widget? media;
    if (locked != null) {
      media = Padding(
        padding: const EdgeInsets.all(6),
        child: OcMediaCard(text: locked, icon: msg.expired != null ? Icons.visibility_off_outlined : Icons.lock_outline_rounded),
      );
    } else if (msg.image != null) {
      media = OcPhotoView(
        url: m.fileUrl(msg.image!.url),
        thumb: msg.image!.thumb,
        width: msg.image!.w,
        height: msg.image!.h,
        label: m.t('chat.viewImage'),
        heroTag: inMenu ? null : msg.id,
        onTap: inMenu ? null : () => m.openPicture(msg),
      );
    } else if (msg.voice != null) {
      media = Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: OcVoiceView(
          peaks: msg.voice!.peaks,
          length: OcFormat.duration(msg.voice!.dur),
          mine: mine,
          onPlay: m.playVoice,
          label: '${m.t('chat.voice')} ${OcFormat.duration(msg.voice!.dur)}',
        ),
      );
    }
    final reactions = m.reactions(msg);
    return OcBubble(
      mine: mine,
      text: msg.text,
      mentions: m.mentionNames,
      time: m.timeLabel(msg),
      author: widget.item.first && m.showAuthor(msg) ? m.author(msg) : null,
      authorColor: m.authorColor(msg),
      badge: m.staffBadge(msg) ? OcTag(m.t('chat.partnerTag')) : null,
      forwarded: msg.fwd == true ? m.t('fwd.label') : null,
      quote: msg.reply == null
          ? null
          : OcReplyQuote(
              name: m.quoteName(msg)!,
              text: m.quoteText(msg),
              mine: mine,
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
      onDoubleTap: inMenu || !m.canReact ? null : () => m.react(msg, 'fire'),
      semanticsLabel: inMenu ? null : '${mine ? m.t('chat.you') : m.author(msg)}, ${m.time(msg)}',
    );
  }

  /// "Didn't send · Tap to retry": Retry / Delete in the same menu as a long-press, next to the message
  Future<void> _failedMenu(BuildContext context) async {
    final m = widget.m, msg = widget.item.m;
    final picked = await showOcMessageMenu(
      context,
      message: _bubble(context, inMenu: true),
      mine: true,
      reactions: const [],
      actions: m.failedActions,
      closeLabel: m.t('md.close'),
    );
    await m.retry(msg, picked);
  }

  Future<void> _menu(BuildContext context) async {
    final m = widget.m, msg = widget.item.m;
    final actions = m.actions(msg);
    if (actions.isEmpty && !m.canReact) return;
    final picked = await showOcMessageMenu(
      context,
      message: _bubble(context, inMenu: true),
      mine: m.mine(msg),
      reactions: m.canReact && !msg.id.startsWith('local-')
          ? [
              for (final r in m.reactionChoices(msg))
                OcMenuReaction(id: r.key, emoji: r.emoji, selected: r.mine, label: m.t('chat.reactAria', {'name': r.key})),
            ]
          : const [],
      actions: actions,
      closeLabel: m.t('md.close'),
    );
    if (picked != null) await m.act(msg, picked);
  }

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
          widget.item.last
              ? OcPressable(
                  onTap: msg.by == null ? null : () => m.openPerson(msg.by),
                  label: m.author(msg),
                  child: OcAvatar(
                    name: m.author(msg),
                    gradient: m.chat.profiles[msg.by]?.gradient,
                    photo: m.chat.profiles[msg.by]?.avatarUrl == null ? null : m.fileUrl(m.chat.profiles[msg.by]!.avatarUrl!),
                    size: 30,
                  ),
                )
              : const SizedBox(width: 30),
          const SizedBox(width: 8),
        ],
        Flexible(child: m.hidden(msg) ? OcSpoilerPill(label: m.t('app.shieldTap'), onTap: () => m.reveal(msg)) : _bubble(context)),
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
    return Padding(
      padding: EdgeInsets.only(top: widget.item.first ? 6 : 2),
      child: row,
    );
  }
}

/// The header opens the person or group card; a room without one (lounge, match) is not a button (and not faded).
class _HeaderTap extends StatelessWidget {
  const _HeaderTap({required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      onTap == null ? KeyedSubtree(key: const Key('conversation-header'), child: child) : OcPressable(key: const Key('conversation-header'), onTap: onTap, scale: .98, child: child);
}
