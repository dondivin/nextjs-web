import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import '../story_post/story_post_viewmodel.dart';
import 'chat_list_viewmodel.dart';

/// B1 Chat list, the app's home.
class ChatListView extends StackedView<ChatListViewModel> {
  const ChatListView({super.key});

  @override
  Widget builder(BuildContext context, ChatListViewModel m, Widget? child) {
    final p = context.oc;
    final rows = m.rows;
    Widget avatar(OcRoom r, {double size = 52}) {
      final pic = m.picture(r);
      return OcAvatar(name: pic.name, gradient: pic.gradient, photo: pic.photo, online: pic.online, size: size);
    }

    // what is above the chats, inside the list (under the filter tabs, which stay). What comes and goes there does so softly, and moves nothing for who has
    // scrolled past it.
    Widget comes(Widget? child, {double bottom = OcSpace.m, double side = OcSpace.l}) => OcSteadySliver(
          child: OcComing(child: child == null ? null : Padding(padding: EdgeInsets.fromLTRB(side, 0, side, bottom), child: child)),
        );
    final all = m.selectedTab == OcRoomFilter.all && !m.onBreak;
    final top = <Widget>[
      comes(!m.catchUp
          ? null
          : OcSurface(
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
            )),
      comes(m.onBreak ? _BreakCard(m) : null),
      comes(
        side: 0,
        bottom: OcSpace.s,
        !all || m.online.isEmpty
            ? null
            : OcPeopleStrip(
                title: m.onlineTitle,
                people: [
                  for (final id in m.online.take(30))
                    OcStripPerson(id: id, name: m.person(id).name, avatar: OcAvatar(name: m.person(id).name, gradient: m.person(id).gradient, photo: m.person(id).photo, online: true)),
                ],
                trailing: m.guestsLine == null ? null : Text(m.guestsLine!, style: OcType.meta.copyWith(color: p.inkSoft)),
                onTap: m.openPerson,
              ),
      ),
      comes(all && m.requests.isNotEmpty ? _RequestsCard(m) : null),
    ];

    /// one chat as a row: the chat list, the Groups tab and the channels of the Updates tab draw it the same way
    Widget roomRow(OcRoomRow row) {
      final r = row.room;
      if (m.onBreak) {
        return Opacity(
          opacity: .55,
          child: OcChatRow(key: ValueKey(r.id), avatar: avatar(r), title: r.title, preview: m.t('app.paused'), semanticsLabel: '${r.title}, ${m.t('app.paused')}', onTap: () => m.open(r)),
        );
      }
      OcChatRow chatRow({BuildContext? at, bool lifted = false}) => OcChatRow(
            key: lifted ? null : ValueKey(r.id),
            avatar: avatar(r),
            title: r.title,
            tags: [for (final t in m.tags(r)) OcTag(t)],
            lead: row.previewKind == OcPreviewKind.draft ? m.t('app.draft') : null,
            preview: row.preview,
            accentPreview: row.previewKind == OcPreviewKind.typing || row.previewKind == OcPreviewKind.invite,
            time: m.time(row),
            unread: row.unread,
            marked: row.marked,
            ticks: row.tick,
            muted: row.muted,
            pinned: m.chat.isPinned(r.id),
            locked: m.isLocked(r),
            semanticsLabel: m.rowLabel(row),
            onTap: lifted ? null : () => m.open(r),
            onLongPress: lifted ? null : () => m.rowActions(row, from: ocPlaceOf(at), preview: OcSurface(kind: OcSurfaceKind.sheet, radius: 24, child: chatRow(lifted: true))),
          );
      return Builder(key: ValueKey('place-${r.id}'), builder: (at) => chatRow(at: at));
    }

    Widget body;
    if (rows.isEmpty && m.loading) {
      // only right after signing in (the phone keeps nothing yet): still rows in the shape of chats and a line saying
      // what happens; the list then appears once, complete. Every later start shows the chats kept on the phone.
      body = SliverToBoxAdapter(
        child: Semantics(
          key: const Key('chats-loading'),
          label: m.t('app.loadingChats'),
          child: ExcludeSemantics(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.screen, OcSpace.m),
                child: Text(m.t('app.loadingChats'), style: OcType.meta.copyWith(color: p.inkSoft)),
              ),
              for (var i = 0; i < 6; i++) Opacity(opacity: 1 - i * .14, child: const OcSkeletonRow()),
            ]),
          ),
        ),
      );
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
          return roomRow(row);
        },
      );
    }

    IconData tabIcon(OcHomeTab tab) => switch (tab) {
          OcHomeTab.chats => Icons.chat_bubble_outline_rounded,
          OcHomeTab.updates => Icons.donut_large_rounded,
          OcHomeTab.groups => Icons.groups_outlined,
          OcHomeTab.matches => Icons.sports_soccer_rounded,
          OcHomeTab.watch => Icons.live_tv_outlined,
          OcHomeTab.radio => Icons.podcasts_rounded,
          OcHomeTab.calls => Icons.call_outlined,
        };
    return OcPageNotes(child: Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      resizeToAvoidBottomInset: false,   // (nothing is typed here: the dock stays down behind a dialog with a field)
      // the tabs side by side: swipe between them, or tap the dock and the pages slide there; each keeps its place
      body: OcSwipePages(index: m.tabIndex, onChanged: m.dock, position: m.swipe, children: [
        for (final tab in m.homeTabs)
          switch (tab) {
            OcHomeTab.updates => _UpdatesTab(m, roomRow: roomRow),
            OcHomeTab.groups => _GroupsTab(m, roomRow: roomRow),
            OcHomeTab.calls => _CallsTab(m),
            OcHomeTab.chats || OcHomeTab.matches || OcHomeTab.watch || OcHomeTab.radio =>
            // (no pull-to-refresh: the list is the phone's own copy, kept up to date by the stream and the sync)
            _HomeTab(
              m,
              // (the name stands for itself: the logo is the page's title)
              title: Align(alignment: Alignment.centerLeft, child: OcLogo(size: 30, bubble: p.action, marks: p.onAction, word: m.siteName, wordColor: p.ink, wordSize: 24, label: m.siteName)),
              // (with the header: they stay while the chats scroll)
              under: Padding(
                padding: const EdgeInsets.only(bottom: OcSpace.s),
                child: OcFilterTabs<Object>(items: m.tabs, selected: m.selectedTab, onSelect: m.setFilter, labelOf: m.tabLabel, onLongPress: m.folderActions),
              ),
              slivers: [
              ...top,
              // (the chats come in softly, once: after loading, and when another filter shows another list)
              TweenAnimationBuilder<double>(
                key: ValueKey((m.selectedTab, rows.isEmpty, m.loading && rows.isEmpty)),
                // (with the page when it opens: they are there already)
                tween: Tween(begin: context.reduceMotion || context.pageComingIn ? 1 : 0, end: 1),
                duration: context.motion(OcMotion.colour),
                builder: (_, t, sliver) => SliverOpacity(opacity: t, alwaysIncludeSemantics: true, sliver: sliver),
                child: body,
              ),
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
              ],
            ),
          },
      ]),
      // the tab's main action (new chat, story, group, call), above the dock at the right
      floatingActionButton: m.fab == null
          ? null
          // (lined up with the dock's right edge: it is 20 from the side, the button's place 16)
          : Padding(padding: const EdgeInsets.only(right: 4), child: OcFab(key: const Key('home-fab'), icon: m.fab!.icon, label: m.fab!.label, onTap: m.fab!.onTap)),
      bottomNavigationBar: OcDock(
        index: m.tabIndex,
        swipe: m.swipe,
        onSelect: m.dock,
        items: [for (final tab in m.homeTabs) OcDockItem(icon: tabIcon(tab), label: m.t('app.dock.${tab.name}'))],
      ),
    ));
  }

  @override
  ChatListViewModel viewModelBuilder(BuildContext context) => ChatListViewModel();
}

/// One tab of the home: its header (the title or the logo, search, my picture), which stays while the list moves under it,
/// the page's line, then the list, with room for the dock at the bottom.
class _HomeTab extends StatefulWidget {
  const _HomeTab(this.m, {required this.title, required this.slivers, this.under});
  final ChatListViewModel m;
  final Widget title;

  /// under the title, and staying with it (the filter tabs of the chats)
  final Widget? under;
  final List<Widget> slivers;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  /// something of the list is under the header: a fine line says so
  bool _under = false;

  bool _scrolled(ScrollMetricsNotification n) => _look(n.metrics, n.depth);
  bool _look(ScrollMetrics x, int depth) {
    // (not the rows that scroll sideways inside the list)
    if (depth == 0 && x.axis == Axis.vertical && (x.pixels > 1) != _under) setState(() => _under = !_under);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m, p = context.oc;
    return OcBackground(
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            key: const Key('home-header'),
            padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.m, OcSpace.s),
            child: Row(children: [
              Expanded(child: widget.title),
              OcIconButton(icon: Icons.search_rounded, label: m.t('chat.searchRooms'), onTap: m.search),
              const SizedBox(width: OcSpace.xs),
              OcPressable(
                label: m.t('auth.accountAria'),
                onTap: m.account,
                child: SizedBox.square(
                  dimension: OcShapes.tap,
                  // the button says "Your account", not the avatar's name too
                  child: ExcludeSemantics(child: Center(child: OcAvatar(name: m.myName, gradient: m.myGradient, photo: m.myPhoto, size: 40))),
                ),
              ),
            ]),
          ),
          ?widget.under,
          AnimatedOpacity(
            opacity: _under ? 1 : 0,
            duration: context.motion(OcMotion.swap),
            child: Container(height: 1, color: p.line),
          ),
          const OcPageNoteSlot(),
          Expanded(
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) => _look(n.metrics, n.depth),
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: _scrolled,
                child: CustomScrollView(slivers: [...widget.slivers, const SliverToBoxAdapter(child: SizedBox(height: OcDock.space))]),
              ),
            ),
          ),
        ]),
      ),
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
                Text(m.requestsTitle, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink)),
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
          Expanded(child: Text(m.t('app.breakOn'), style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink))),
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

/// The stories row (V2 chat list): my story first (a + when I have none), then people with new stories (the ring),
/// then the ones I watched (a thin line), muted people last and faded. All from the phone's copy.
class _StoriesRow extends StatelessWidget {
  const _StoriesRow(this.m);
  final ChatListViewModel m;

  Future<void> _add(BuildContext context) async {
    final id = await showOcMenu(
      context,
      title: m.t('stories.newTitle'),
      closeLabel: m.t('stories.close'),
      grid: true,
      actions: [
        OcMenuAction(id: 'text', label: m.t('stories.text'), icon: Icons.text_fields_rounded),
        OcMenuAction(id: 'photo', label: m.t('stories.photo'), icon: Icons.photo_outlined),
        OcMenuAction(id: 'video', label: m.t('stories.video'), icon: Icons.video_library_outlined),
        OcMenuAction(id: 'camera', label: m.t('stories.camera'), icon: Icons.photo_camera_outlined),
        OcMenuAction(id: 'privacy', label: m.t('stories.privacy'), icon: Icons.lock_outline_rounded, aside: true),
      ],
    );
    switch (id) {
      case 'privacy':
        await m.openStoryPrivacy();
      case 'text' || 'photo' || 'video' || 'camera':
        await m.newStory(OcStoryStart.values.byName(id!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final people = m.stories.others;
    Widget item({required Key key, required String label, required Widget avatar, required VoidCallback onTap, VoidCallback? onLongPress, bool faded = false}) => OcPressable(
          key: key,
          onTap: onTap,
          onLongPress: onLongPress,
          label: label,
          child: Opacity(
            opacity: faded ? .55 : 1,
            child: SizedBox(
              width: 68,
              child: Column(children: [
                avatar,
                const SizedBox(height: 6),
                ExcludeSemantics(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(color: p.ink))),
              ]),
            ),
          ),
        );

    // my picture with the + (a tap on it, or a long press anywhere: a new story)
    Widget mine() => SizedBox.square(
                  dimension: 56 * 1.22,
                  child: Center(
                    child: Stack(clipBehavior: Clip.none, children: [
                  OcAvatar(name: m.myName, gradient: m.myGradient, photo: m.myPhoto, size: 56, story: m.hasMyStory ? false : null),
                  // the + : a new story (a tap on it, or a long press anywhere)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Semantics(
                      button: true,
                      label: m.t('stories.add'),
                      child: GestureDetector(
                        key: const Key('story-add'),
                        onTap: () => _add(context),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(color: p.action, shape: BoxShape.circle, border: Border.all(color: p.ground, width: 2)),
                          child: Icon(Icons.add_rounded, size: 16, color: p.onAction),
                        ),
                      ),
                    ),
                  ),
                ]),
                  ),
                );

    // nobody else has a story: my story is a row on a card with a hint, not a lone circle
    if (people.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _Section(m.t('stories.title'), first: true),
        OcCardGroup(children: [
          OcListRow(
            key: const Key('story-mine'),
            leading: mine(),
            title: m.postingStory ? m.t('stories.sending') : m.t('stories.mine'),
            subtitle: m.hasMyStory ? null : m.t('stories.addHint'),
            onTap: () => m.hasMyStory ? m.openMyStory() : _add(context),   // (none yet: which kind)
            onLongPress: () => _add(context),
          ),
        ]),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      _Section(m.t('stories.title'), first: true),
      SizedBox(
        height: 82 + OcType.lineOf(context, OcType.tiny),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
          itemCount: people.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: OcSpace.s),
          itemBuilder: (_, i) {
            if (i == 0) {
              return item(
                key: const Key('story-mine'),
                label: m.postingStory ? m.t('stories.sending') : m.t('stories.mine'),
                onTap: () => m.hasMyStory ? m.openMyStory() : _add(context),   // (none yet: which kind)
                onLongPress: () => _add(context),
                avatar: mine(),
              );
            }
            final a = people[i - 1];
            final pic = m.person(a.uid);
            return item(
              key: Key('story-${a.uid}'),
              label: pic.name.split(' ').first,
              faded: a.muted == true,
              onTap: () => m.openStories(a.uid),
              avatar: OcAvatar(name: pic.name, gradient: pic.gradient, photo: pic.photo, size: 56, story: m.stories.unseen(a.uid)),
            );
          },
        ),
      ),
    ]);
  }
}

/// Updates, Groups or Calls: the tab with its name as the title.
class _TabPage extends StatelessWidget {
  const _TabPage(this.m, {required this.title, required this.slivers});
  final ChatListViewModel m;
  final String title;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) => _HomeTab(
        m,
        title: Semantics(header: true, child: Text(title, style: OcType.title.copyWith(color: context.oc.ink))),
        slivers: slivers,
      );
}

/// An action at the top of a tab ("New group", "Find channels"): a bare brand icon, the name, the chevron; on a card.
Widget _action(BuildContext context, {required Key key, required IconData icon, required String title, required VoidCallback onTap}) {
  final p = context.oc;
  return OcListRow(
    key: key,
    leading: SizedBox.square(dimension: 28, child: Icon(icon, size: 24, color: p.action)),
    title: title,
    trailing: Icon(Icons.chevron_right_rounded, size: 22, color: p.inkSoft),
    onTap: onTap,
  );
}

/// A small section title inside a tab ("Channels").
class _Section extends StatelessWidget {
  const _Section(this.text, {this.first = false});
  final String text;

  /// the first heading of a page sits closer to the title
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(OcSpace.screen, first ? OcSpace.xs : OcSpace.l, OcSpace.screen, OcSpace.s),
        child: Semantics(header: true, child: Text(text, style: OcType.heading.copyWith(color: context.oc.ink))),
      );
}

/// Updates (WhatsApp's way): the stories, then the channels I follow.
class _UpdatesTab extends StatelessWidget {
  const _UpdatesTab(this.m, {required this.roomRow});
  final ChatListViewModel m;
  final Widget Function(OcRoomRow) roomRow;

  @override
  Widget build(BuildContext context) {
    final channels = m.channelRows;
    return _TabPage(m, title: m.t('app.dock.updates'), slivers: [
      if (m.showStories) SliverToBoxAdapter(child: _StoriesRow(m)),
      SliverToBoxAdapter(child: _Section(m.t('updates.channels'))),
      SliverToBoxAdapter(
        child: OcCardGroup(children: [
          if (m.canCreateChannel) _action(context, key: const Key('channels-new'), icon: Icons.campaign_outlined, title: m.t('groups.newChannel'), onTap: m.newChannel),
          _action(context, key: const Key('channels-find'), icon: Icons.explore_outlined, title: m.t('groups.findChannels'), onTap: m.findChannels),
        ]),
      ),
      if (channels.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.screen + 4, OcSpace.m, OcSpace.screen + 4, 0),
            child: Text(m.t('updates.noChannels'), style: OcType.meta.copyWith(color: context.oc.inkSoft)),
          ),
        )
      else
        SliverPadding(padding: const EdgeInsets.only(top: OcSpace.s), sliver: SliverList.list(children: [for (final r in channels) roomRow(r)])),
    ]);
  }
}

/// Groups: start one, then the groups I'm in (channels are in Updates).
class _GroupsTab extends StatelessWidget {
  const _GroupsTab(this.m, {required this.roomRow});
  final ChatListViewModel m;
  final Widget Function(OcRoomRow) roomRow;

  @override
  Widget build(BuildContext context) {
    final groups = m.groupRows;
    return _TabPage(m, title: m.t('app.dock.groups'), slivers: [
      SliverToBoxAdapter(
        child: OcCardGroup(children: [
          if (m.canCreate) _action(context, key: const Key('groups-new'), icon: Icons.group_add_outlined, title: m.t('groups.new'), onTap: m.newRoom),
          _action(context, key: const Key('groups-find'), icon: Icons.explore_outlined, title: m.t('groups.findGroups'), onTap: m.findGroups),
        ]),
      ),
      if (groups.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: OcSpace.s),
            child: OcEmptyState(icon: Icons.groups_outlined, ghost: true, title: m.t('home.groupsEmptyTitle'), text: m.t('home.groupsEmptyText')),
          ),
        )
      else
        SliverPadding(padding: const EdgeInsets.only(top: OcSpace.s), sliver: SliverList.list(children: [for (final r in groups) roomRow(r)])),
    ]);
  }
}

/// Calls: my history, newest first (missed in red), with a button to call back; held down, remove it.
class _CallsTab extends StatelessWidget {
  const _CallsTab(this.m);
  final ChatListViewModel m;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final calls = m.callRows;
    return _TabPage(m, title: m.t('app.dock.calls'), slivers: [
      // a new call: my contacts (like "New group" on Groups)
      SliverToBoxAdapter(
        child: OcCardGroup(children: [_action(context, key: const Key('calls-new'), icon: Icons.add_call, title: m.t('calls.new'), onTap: m.newCall)]),
      ),
      SliverToBoxAdapter(
        child: OcComing(
          child: m.openCalls.isEmpty
              ? null
              : Column(children: [
                  for (final c in m.openCalls)
                    OcLiveCallBar(key: Key('call-open-${c.id}'), video: m.openCallVideo(c), title: m.t('gcall.on'), people: m.openCallNames(c), join: m.t('gcall.join'), onJoin: () => m.joinCall(c)),
                ]),
        ),
      ),
      if (calls.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: OcSpace.s),
            child: OcEmptyState(icon: Icons.call_outlined, ghost: true, title: m.t('home.callsEmptyTitle'), text: m.t('home.callsEmptyText')),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.only(top: OcSpace.s),
          sliver: SliverList.builder(
          itemCount: calls.length,
          itemBuilder: (context, i) {
            final c = calls[i];
            final who = c.who, missed = c.missed, time = m.chat.listTime(c.at);
            return OcPressable(
              key: Key('call-${c.id}'),
              onTap: () => m.openCall(c),
              onLongPress: () => m.callActions(c),
              label: '${who.name}, ${c.line}, $time',
              scale: .99,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen, vertical: 10),
                child: Row(children: [
                  OcAvatar(name: who.name, gradient: who.gradient, photo: who.photo, size: 52),
                  const SizedBox(width: OcSpace.m),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(who.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.name.copyWith(color: missed ? p.bad : p.ink)),
                      const SizedBox(height: 2),
                      Row(children: [
                        Icon(c.out ? Icons.call_made_rounded : Icons.call_received_rounded, size: 16, color: missed ? p.bad : p.ok),
                        const SizedBox(width: 4),
                        Flexible(child: Text('$time · ${c.line}', maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft))),
                      ]),
                    ]),
                  ),
                  OcIconButton(
                    bare: true,
                    icon: c.group != null && c.group!.invited == null ? Icons.chat_bubble_outline_rounded : (c.video ? Icons.videocam_outlined : Icons.call_outlined),
                    label: c.group != null ? m.t(c.group!.invited == null ? 'gcall.openChat' : 'gcall.again') : (c.video ? m.t('calls.videoCall') : m.t('calls.voiceCall')),
                    onTap: () => m.openCall(c),
                  ),
                ]),
              ),
            );
          },
          ),
        ),
    ]);
  }
}
