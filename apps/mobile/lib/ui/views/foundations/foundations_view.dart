import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_style.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'foundations_viewmodel.dart';

/// Developer gallery of the shared layer (texts here are sample data, not app texts).
class FoundationsView extends StackedView<FoundationsViewModel> {
  const FoundationsView({super.key});

  @override
  Widget builder(BuildContext context, FoundationsViewModel m, Widget? child) {
    final p = context.oc;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: OcBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: OcDock.space),
            children: [
              OcHeader(
                title: 'Foundations',
                subtitle: '${m.palette.label} · ${m.style.label} · ${m.who} · stream ${m.liveState}',
                large: true,
                actions: [
                  OcIconButton(icon: p.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, label: 'Night', onTap: m.toggleNight),
                  OcIconButton(icon: m.signedIn ? Icons.logout_rounded : Icons.login_rounded, label: m.signedIn ? 'Sign out' : 'Sign in', onTap: m.leave),
                ],
              ),
              const OcSectionTitle('Theme'),
              _Wrap([for (final x in m.palettes) OcChip(label: x.label, selected: x.id == m.palette.id, onTap: () => m.setPalette(x))]),
              const OcSectionTitle('Style'),
              _Wrap([for (final s in OcStyle.values) OcChip(label: s.label, selected: s == m.style, onTap: () => m.setStyle(s))]),
              const OcSectionTitle('Type'),
              _Pad(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Display 36 / 800', style: OcType.display.copyWith(color: p.ink)),
                Text('Title 26 / 700', style: OcType.title.copyWith(color: p.ink)),
                Text('Name 19.5 / 700', style: OcType.name.copyWith(color: p.ink)),
                Text('Row 18.5 / 600', style: OcType.row.copyWith(color: p.ink)),
                Text('Message 18.5 / 500', style: OcType.message.copyWith(color: p.ink)),
                Text('Small 17 / 500', style: OcType.small.copyWith(color: p.ink)),
                Text('Meta 15.5 / 500, 20:14 · 2,184', style: OcType.meta.copyWith(color: p.inkSoft)),
                Text('2 – 1', style: OcType.score(40).copyWith(color: p.ink)),
              ])),
              const OcSectionTitle('Actions'),
              _Pad(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                OcButton(label: 'Join the room', onTap: m.pressBusy, busy: m.isBusy, expand: true),
                const SizedBox(height: OcSpace.s),
                Row(children: [
                  Expanded(child: OcButton(label: 'Later', kind: OcButtonKind.soft, onTap: () {}, expand: true)),
                  const SizedBox(width: OcSpace.s),
                  Expanded(child: OcButton(label: 'Leave', kind: OcButtonKind.danger, onTap: m.confirm, expand: true)),
                ]),
                const SizedBox(height: OcSpace.s),
                Row(children: [
                  OcIconButton(icon: Icons.search_rounded, label: 'Search', onTap: () {}),
                  const SizedBox(width: OcSpace.s),
                  OcIconButton(icon: Icons.add_rounded, label: 'New', filled: true, onTap: m.options),
                  const SizedBox(width: OcSpace.s),
                  OcIconButton(icon: Icons.notifications_none_rounded, label: 'Alerts', onTap: () {}, badge: const OcBadge(count: 3)),
                  const SizedBox(width: OcSpace.l),
                  OcTextLink(label: 'Text link', onTap: () {}),
                  const Spacer(),
                  OcSwitch(value: m.muted, onChanged: m.setMuted, label: 'Muted'),
                ]),
                if (m.last.isNotEmpty) Text(m.last, style: OcType.meta.copyWith(color: p.inkSoft)),
              ])),
              const OcSectionTitle('Filters'),
              OcFilterTabs<String>(items: const ['All', 'Groups', 'Matches', 'Live 2'], selected: m.filter, onSelect: m.setFilter, labelOf: (s) => s),
              const OcSectionTitle('Fields'),
              const _Pad(Column(children: [
                OcTextField(label: 'Email', hint: 'you@example.com', keyboard: TextInputType.emailAddress),
                SizedBox(height: OcSpace.m),
                OcTextField(label: 'Password', secret: true, error: 'At least 8 characters'),
              ])),
              const SizedBox(height: OcSpace.m),
              _Pad(OcSearchField(controller: TextEditingController(), hint: 'Search chats')),
              const OcSectionTitle('Rows'),
              const OcListRow(
                leading: OcAvatar(name: 'Ana Ruiz', gradient: 'linear-gradient(135deg, #ff7a59, #ff3d77)', online: true),
                title: 'Ana Ruiz',
                subtitle: 'See you at the match!',
                meta: '20:14',
                bold: true,
                trailing: OcBadge(count: 2),
              ),
              OcListRow(
                leading: const OcAvatar(name: 'Derby Day', gradient: 'linear-gradient(135deg, #3a7bd5, #00d2ff)', story: true),
                title: 'Derby Day',
                subtitle: 'Ben: what a goal',
                meta: 'Yesterday',
                trailing: OcBadge(count: 128, muted: m.muted),
                onTap: () {},
              ),
              const OcListRow(leading: OcAvatar(name: 'cleo', story: false), title: 'Cleo', subtitle: 'Seen story', trailing: OcLiveTag(text: "LIVE 67'")),
              const OcSkeleton(child: Column(children: [OcSkeletonRow(), OcSkeletonRow()])),
              const OcSectionTitle('Bubbles'),
              const _Pad(Column(children: [
                OcBubble(mine: false, author: 'Ben', text: 'Did you see that free kick?', time: '20:12', last: false),
                SizedBox(height: 3),
                OcBubble(mine: false, text: 'Top corner 🔥', time: '20:12', first: false),
                SizedBox(height: OcSpace.s),
                OcBubble(mine: true, text: 'Unreal. 2 – 1 now', time: '20:13', tick: OcTick.read),
              ])),
              const OcSectionTitle('Every theme × this style'),
              _Pad(Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, children: [for (final x in m.palettes) OcThemePreview(palette: x, style: m.style)])),
              const OcSectionTitle('Empty and error'),
              const OcEmptyState(icon: Icons.forum_outlined, title: 'No chats yet', text: 'Join a room to start talking.'),
              OcErrorState(message: 'No connection', retryLabel: 'Try again', offline: true, onRetry: () {}),
            ],
          ),
        ),
      ),
      bottomNavigationBar: OcDock(
        index: m.dock,
        onSelect: m.setDock,
        items: const [
          OcDockItem(icon: Icons.chat_bubble_outline_rounded, label: 'Chats', count: 4),
          OcDockItem(icon: Icons.call_outlined, label: 'Calls'),
          OcDockItem(icon: Icons.radio_outlined, label: 'Radio'),
          OcDockItem(icon: Icons.live_tv_outlined, label: 'Watch'),
        ],
      ),
    );
  }

  @override
  FoundationsViewModel viewModelBuilder(BuildContext context) => FoundationsViewModel();
}

class _Pad extends StatelessWidget {
  const _Pad(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen), child: child);
}

class _Wrap extends StatelessWidget {
  const _Wrap(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => _Pad(Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, children: children));
}
