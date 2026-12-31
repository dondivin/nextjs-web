import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../constants/oc_features.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'search_viewmodel.dart';

/// B2 Search · B2h before typing · B2n no results.
class SearchView extends StackedView<SearchViewModel> {
  const SearchView({super.key, this.people = false, this.text = ''});

  final bool people;
  final String text;

  @override
  Widget builder(BuildContext context, SearchViewModel m, Widget? child) {
    final p = context.oc;
    String label(OcSearchFilter f) => switch (f) {
          OcSearchFilter.everything => m.t('app.search.everything'),
          OcSearchFilter.people => m.t('people.title'),
          OcSearchFilter.groups => m.t('app.tab.groups'),
          OcSearchFilter.matches => m.t('chat.filter.matches'),
        };
    Widget section(String text, {Widget? action}) => OcSectionTitle(text, action: action);

    final children = <Widget>[];
    if (!m.typing) {
      final recent = m.recent;
      if (recent.isNotEmpty) {
        children
          ..add(section(m.t('app.search.recent'), action: OcTextLink(label: m.t('app.search.clearRecent'), onTap: m.clearRecent, muted: true)))
          ..add(OcInset(Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, children: [for (final s in recent) OcChip(label: s, icon: Icons.history_rounded, onTap: () => m.useRecent(s))])));
      }
      children.add(OcComing(
        child: m.suggested.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: OcSpace.l),
                child: OcPeopleStrip(
          title: m.t('people.online'),
          people: [
            for (final id in m.suggested)
              OcStripPerson(
                id: id,
                name: m.chat.nameOf(id),
                avatar: OcAvatar(name: m.chat.nameOf(id), gradient: m.chat.profiles[id]?.gradient, photo: m.photoOf(m.chat.profiles[id]?.avatarUrl), online: true),
              ),
          ],
          onTap: m.openPerson,
        )),
      ));
      if (recent.isEmpty && m.suggested.isEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 60),
          child: OcEmptyState(icon: Icons.search_rounded, title: m.t(m.canFindPeople ? 'chat.searchPlaceholder2' : 'chat.searchPlaceholder'), text: m.canFindPeople ? m.t('people.byUsername') : null),
        ));
      }
    } else if (m.nothing) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 60),
        child: OcEmptyState(
          icon: Icons.search_off_rounded,
          title: m.t('app.search.none', {'q': m.q}),
          text: m.t(m.showPeople ? 'people.byUsername' : 'app.search.noneBody'),
          action: m.t('app.search.clear'),
          onAction: m.clear,
        ),
      ));
    } else {
      final chats = m.chats;
      if (chats.isNotEmpty) {
        children.add(section(m.t('app.search.chats')));
        // flat rows, like the chat list and the people below (no card around them)
        for (var i = 0; i < chats.length; i++) {
          children.add(_RoomResult(room: chats[i], m: m));
        }
      }
      final hits = m.messageHits;
      if (hits.isNotEmpty) {
        children.add(section(m.t('app.search.messages')));
        // flat rows, like the chat list and the people below (no card around them)
        for (var i = 0; i < hits.length; i++) {
          children.add(_MessageResult(hit: hits[i], m: m));
        }
      }
      // (nobody has this @username: only said to who looked for one, or when nothing else was found)
      final nobody = m.people.isEmpty && !m.searchingPeople && children.isNotEmpty && m.filter != OcSearchFilter.people && !m.q.startsWith('@');
      if (m.showPeople && !nobody) {
        children.add(section(m.t('people.title')));
        if (m.tooShort) {
          children.add(OcInset(Text(m.t('app.search.twoLetters'), style: OcType.meta.copyWith(color: p.inkSoft))));
        } else if (m.byName) {
          children.add(OcInset(Text(m.t('people.byUsername'), key: const Key('people-by-username'), style: OcType.meta.copyWith(color: p.inkSoft))));
        } else if (m.searchingPeople) {
          children.add(const OcSkeleton(child: Column(children: [OcSkeletonRow(), OcSkeletonRow()])));
        } else if (m.people.isEmpty) {
          children.add(OcInset(Text(m.t('people.noUsername'), style: OcType.meta.copyWith(color: p.inkSoft))));
        } else {
          for (final x in m.people) {
            final rel = m.relation(x.uid);
            children.add(OcChatRow(
              avatar: OcAvatar(name: x.name, gradient: x.gradient ?? x.color, photo: m.photoOf(x.avatarUrl), online: m.chat.isOnline(x.uid), size: 44),
              title: x.name,
              highlight: m.q,
              tags: [if (x.staff == true) OcTag(m.t('chat.partnerTag'))],
              preview: rel ?? m.handleOf(x) ?? '',
              accentPreview: rel != null,
              onTap: () => m.openPerson(x.uid),
            ));
          }
        }
      }
    }

    return OcPageNotes(child: Scaffold(
      backgroundColor: Colors.transparent,
      body: OcBackground(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.l, OcSpace.s),
              child: Row(children: [
                OcBackButton(label: m.t('app.back')),
                const SizedBox(width: OcSpace.xs),
                Expanded(child: OcSearchField(controller: m.query, hint: m.t('app.search.hint'), onChanged: m.changed, autofocus: true, clearLabel: m.t('app.search.clear'))),
              ]),
            ),
            if (m.typing)
              Padding(
                padding: const EdgeInsets.only(bottom: OcSpace.s),
                child: OcFilterTabs<OcSearchFilter>(
                  items: [OcSearchFilter.everything, if (m.canFindPeople) OcSearchFilter.people, OcSearchFilter.groups, if (OcFeatures.matches) OcSearchFilter.matches],
                  selected: m.filter,
                  onSelect: m.setFilter,
                  labelOf: label,
                ),
              ),
            const OcPageNoteSlot(padding: EdgeInsets.fromLTRB(OcSpace.screen, 0, OcSpace.screen, OcSpace.s)),
            Expanded(
              child: OcSoftEdge(child: OcSections(
                builder: (context, pieces) => ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(bottom: OcSpace.xxxl),
                  children: pieces,
                ),
                children: children,
              )),
            ),
          ]),
        ),
      ),
    ));
  }

  @override
  SearchViewModel viewModelBuilder(BuildContext context) => SearchViewModel(people: people, text: text);
}

class _RoomResult extends StatelessWidget {
  const _RoomResult({required this.room, required this.m});
  final OcRoom room;
  final SearchViewModel m;

  @override
  Widget build(BuildContext context) {
    final row = m.chat.row(room);
    final g = room.group;
    final pic = room.isPerson ? m.chat.profiles[room.uid] : null;
    return OcChatRow(
      avatar: room.isMatch
          ? SizedBox(width: 44, height: 44, child: Center(child: OcCrest(team: room.match!.home, logo: room.match!.hl, size: 30)))
          : OcAvatar(name: room.title, gradient: g?.gradient ?? pic?.gradient, photo: m.photoOf(g?.photo ?? pic?.avatarUrl), online: row.online, size: 44),
      title: room.title,
      highlight: m.q,
      lead: row.previewKind == OcPreviewKind.draft ? m.t('app.draft') : null,
      preview: row.preview,
      unread: row.unread,
      marked: row.marked,
      onTap: () => m.openRoom(room),
    );
  }
}

/// a message the phone's search found: the chat, the words, when; opens the chat on it
class _MessageResult extends StatelessWidget {
  const _MessageResult({required this.hit, required this.m});
  final ({String room, ApiMessage m}) hit;
  final SearchViewModel m;

  @override
  Widget build(BuildContext context) {
    final room = m.roomOf(hit.room);
    final g = room?.group;
    final pic = room != null && room.isPerson ? m.chat.profiles[room.uid] : null;
    final title = m.hitTitle(hit);
    return OcChatRow(
      avatar: OcAvatar(name: title, gradient: g?.gradient ?? pic?.gradient, photo: m.photoOf(g?.photo ?? pic?.avatarUrl), size: 44),
      title: title,
      preview: m.hitPreview(hit),
      time: m.hitTime(hit),
      onTap: () => m.openMessage(hit),
    );
  }
}
