import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'chat_list_viewmodel.dart';

/// B1 Chat list, the app's home.
class ChatListView extends StackedView<ChatListViewModel> {
  const ChatListView({super.key});

  @override
  Widget builder(BuildContext context, ChatListViewModel m, Widget? child) {
    final p = context.oc;
    final rows = m.loading ? const <OcRoomRow>[] : m.rows;
    Widget avatar(OcRoom r, {double size = 52}) {
      final pic = m.picture(r);
      return OcAvatar(name: pic.name, gradient: pic.gradient, photo: pic.photo, online: pic.online, size: size);
    }

    final top = <Widget>[
      // header: logo · search · me
      Padding(
        padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.m, OcSpace.s),
        child: Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: OcLogo(size: 30, bubble: p.action, marks: p.onAction, word: m.siteName, wordColor: p.ink, wordSize: 24, label: m.siteName))),
          if (m.team) ...[
            OcIconButton(icon: Icons.support_agent_rounded, label: m.waiting > 0 ? '${m.t('app.teamInbox')}, ${m.t('app.waitingCount', {'n': m.waiting})}' : m.t('app.teamInbox'), onTap: m.inbox, badge: m.waiting > 0 ? OcBadge(count: m.waiting) : null),
            const SizedBox(width: OcSpace.xs),
          ],
          if (m.canCreate) ...[OcIconButton(icon: Icons.add_rounded, label: m.t('rooms.newAria'), onTap: m.newRoom), const SizedBox(width: OcSpace.xs)],
          OcIconButton(icon: Icons.search_rounded, label: m.t('chat.searchRooms'), onTap: m.search),
          const SizedBox(width: OcSpace.xs),
          OcPressable(
            label: m.guest ? m.t('app.guestTitle') : m.t('auth.accountAria'),
            onTap: m.account,
            child: SizedBox.square(
              dimension: OcShapes.tap,
              // the button says "Your account", not the avatar's name too
              child: ExcludeSemantics(child: Center(
                child: m.guest
                    ? Container(width: 40, height: 40, decoration: BoxDecoration(color: p.soft, shape: BoxShape.circle), child: Icon(Icons.person_outline_rounded, color: p.ink, size: 22))
                    : OcAvatar(name: m.myName, gradient: m.myGradient, photo: m.myPhoto, size: 40),
              )),
            ),
          ),
        ]),
      ),
      if (m.catchUp)
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.m),
          child: OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: OcListRow(
              key: const Key('catch-up'),
              leading: Icon(Icons.history_rounded, color: p.action),
              title: m.t('app.catchUpTitle'),
              subtitle: m.catchUpLine,
              trailing: OcIconButton(icon: Icons.close_rounded, label: m.t('md.close'), onTap: m.dismissCatchUp),
              onTap: m.openCatchUp,
            ),
          ),
        ),
      if (m.onBreak) Padding(padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.m), child: _BreakCard(m)),
      if (m.offline) Padding(padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.m), child: OcBanner(text: m.offlineText, action: m.t('mp.retry'), onAction: m.retry)),
      if (m.guest && !m.loading) Padding(padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.m), child: _GuestCard(m)),
      if (!m.guest && !m.onBreak && m.online.isNotEmpty && m.selectedTab == OcRoomFilter.all)
        Padding(
          padding: const EdgeInsets.only(bottom: OcSpace.s),
          child: OcPeopleStrip(
            title: m.onlineTitle,
            people: [
              for (final id in m.online.take(30))
                OcStripPerson(id: id, name: m.person(id).name, avatar: OcAvatar(name: m.person(id).name, gradient: m.person(id).gradient, photo: m.person(id).photo, online: true)),
            ],
            trailing: m.guestsLine == null ? null : Text(m.guestsLine!, style: OcType.meta.copyWith(color: p.inkSoft)),
            onTap: m.openPerson,
          ),
        ),
      if (!m.guest && !m.onBreak && m.requests.isNotEmpty && m.selectedTab == OcRoomFilter.all) Padding(padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.m), child: _RequestsCard(m)),
      if (!m.loading)
        Padding(
          padding: const EdgeInsets.only(bottom: OcSpace.s),
          child: OcFilterTabs<Object>(items: m.tabs, selected: m.selectedTab, onSelect: m.setFilter, labelOf: m.tabLabel, onLongPress: m.folderActions),
        ),
    ];

    Widget body;
    if (m.loading) {
      body = SliverList.list(children: [const OcSkeleton(child: Column(children: [OcSkeletonRow(), OcSkeletonRow(), OcSkeletonRow(), OcSkeletonRow(), OcSkeletonRow()]))]);
    } else if (rows.isEmpty) {
      body = SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: OcSpace.xxl),
          child: OcEmptyState(
            icon: m.matchTab ? Icons.calendar_month_outlined : m.filter == OcRoomFilter.unread ? Icons.done_all_rounded : Icons.forum_outlined,
            title: m.selectedTab is String ? m.t('app.emptyFolder') : m.matchTab ? m.t('chat.filter.none') : m.filter == OcRoomFilter.unread ? m.t('app.emptyUnread') : m.t('app.emptyGroups'),
          ),
        ),
      );
    } else {
      body = SliverList.separated(
        itemCount: rows.length,
        separatorBuilder: (_, i) => SizedBox(height: rows[i].room.isMatch || (i + 1 < rows.length && rows[i + 1].room.isMatch) ? OcSpace.m : 0),
        itemBuilder: (context, i) {
          final row = rows[i], r = row.room;
          if (r.isMatch) {
            final mt = r.match!;
            return OcMatchCard(
              key: ValueKey(r.id),
              home: mt.home,
              away: mt.away,
              homeLogo: mt.hl,
              awayLogo: mt.al,
              homeScore: mt.hs,
              awayScore: mt.asValue,
              status: m.matchStatus(mt),
              info: m.matchInfo(row),
              live: r.live,
              unread: m.onBreak ? 0 : row.unread,
              preview: m.onBreak ? m.t('app.paused') : m.matchPreview(row),
              semanticsLabel: m.rowLabel(row),
              onTap: () => m.open(r),
              onLongPress: () => m.rowActions(row),   // (the card is big already: the menu says which match)
            );
          }
          if (m.onBreak) {
            return Opacity(
              opacity: .55,
              child: OcChatRow(key: ValueKey(r.id), avatar: avatar(r), title: r.title, preview: m.t('app.paused'), semanticsLabel: '${r.title}, ${m.t('app.paused')}', onTap: () => m.open(r)),
            );
          }
          OcChatRow chatRow({bool lifted = false}) => OcChatRow(
                key: lifted ? null : ValueKey(r.id),
                avatar: avatar(r),
                title: r.title,
                tags: [for (final t in m.tags(r)) OcTag(t)],
                preview: row.preview,
                accentPreview: row.previewKind == OcPreviewKind.typing || row.previewKind == OcPreviewKind.invite,
                time: m.time(row),
                unread: row.unread,
                ticks: row.tick,
                muted: row.muted,
                pinned: m.chat.isPinned(r.id),
                semanticsLabel: m.rowLabel(row),
                onTap: lifted ? null : () => m.open(r),
                onLongPress: lifted ? null : () => m.rowActions(row, preview: OcSurface(kind: OcSurfaceKind.card, radius: 24, child: chatRow(lifted: true))),
              );
          return chatRow();
        },
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: OcBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: p.action,
            onRefresh: m.refresh,
            child: CustomScrollView(slivers: [
              SliverList.list(children: top),
              body,
              if (m.selectedTab == OcRoomFilter.all && m.archivedCount > 0 && !m.onBreak)
                SliverToBoxAdapter(
                  child: OcListRow(
                    key: const Key('archived-row'),
                    leading: SizedBox.square(dimension: 52, child: Icon(Icons.archive_outlined, color: p.inkSoft)),
                    title: m.t('app.archivedRow', {'n': m.archivedCount}),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                    onTap: m.openArchive,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: OcDock.space)),
            ]),
          ),
        ),
      ),
      bottomNavigationBar: OcDock(
        index: 0,
        onSelect: m.dock,
        items: [
          OcDockItem(icon: Icons.chat_bubble_outline_rounded, label: m.t('app.dock.chats')),
          OcDockItem(icon: Icons.sports_soccer_rounded, label: m.t('app.dock.matches')),
          OcDockItem(icon: Icons.live_tv_outlined, label: m.t('app.dock.watch')),
          OcDockItem(icon: Icons.podcasts_rounded, label: m.t('app.dock.radio')),
          OcDockItem(icon: Icons.call_outlined, label: m.t('app.dock.calls')),
        ],
      ),
    );
  }

  @override
  ChatListViewModel viewModelBuilder(BuildContext context) => ChatListViewModel();
}

/// B1g: a guest reads open rooms; offer to make an account.
class _GuestCard extends StatelessWidget {
  const _GuestCard(this.m);
  final ChatListViewModel m;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: 24,
      padding: const EdgeInsets.all(OcSpace.l),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.person_outline_rounded, size: 20, color: p.action),
          const SizedBox(width: OcSpace.s),
          Expanded(child: Text(m.t('app.guestTitle'), style: OcType.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: p.ink))),
        ]),
        const SizedBox(height: 6),
        Text(m.t('auth.guestIntro'), style: OcType.body.copyWith(fontSize: 14, fontWeight: FontWeight.w400, height: 1.45, color: p.inkSoft)),
        const SizedBox(height: OcSpace.m),
        Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OcButton(label: m.t('auth.submitSignUp'), onTap: m.signUp),
          OcTextLink(label: m.t('auth.submitSignIn'), onTap: m.signIn),
        ]),
      ]),
    );
  }
}

/// B4: "3 chat requests · Lena, Hari and 1 more want to chat"
class _RequestsCard extends StatelessWidget {
  const _RequestsCard(this.m);
  final ChatListViewModel m;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final first = m.requests.take(2).toList();
    return OcPressable(
      onTap: m.openRequests,
      scale: .98,
      label: '${m.requestsTitle}. ${m.requestsWho}',
      child: OcSurface(
        kind: OcSurfaceKind.card,
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(children: [
          SizedBox(
            width: 52,
            height: 36,
            child: Stack(children: [
              for (var i = 0; i < first.length; i++)
                Positioned(
                  left: i * 18.0,
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.card, width: 2)),
                    child: OcAvatar(name: m.person(first[i].uid).name, gradient: m.person(first[i].uid).gradient, photo: m.person(first[i].uid).photo, size: 32),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: OcSpace.m),
          Expanded(
            child: ExcludeSemantics(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.requestsTitle, style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.ink)),
                Text(m.requestsWho, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft)),
              ]),
            ),
          ),
          OcBadge(count: m.requests.length),
        ]),
      ),
    );
  }
}

/// I7 on a break: until when, what it means, and the way out.
class _BreakCard extends StatelessWidget {
  const _BreakCard(this.m);
  final ChatListViewModel m;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: 24,
      padding: const EdgeInsets.all(OcSpace.l),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.dark_mode_outlined, color: p.action, size: 22),
          const SizedBox(width: OcSpace.s),
          Expanded(child: Text(m.t('app.breakOn'), style: OcType.body.copyWith(fontWeight: FontWeight.w600, color: p.ink))),
          Text(m.breakUntil, style: OcType.score(20).copyWith(color: p.ink)),
        ]),
        const SizedBox(height: OcSpace.s),
        Text(m.t('app.breakOnBody'), style: OcType.meta.copyWith(color: p.inkSoft)),
        const SizedBox(height: OcSpace.m),
        OcButton(key: const Key('break-end'), label: m.t('app.breakEnd'), kind: OcButtonKind.soft, onTap: m.endBreak, expand: true),
      ]),
    );
  }
}
