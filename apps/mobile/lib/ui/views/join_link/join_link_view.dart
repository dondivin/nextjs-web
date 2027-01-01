import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'join_link_viewmodel.dart';

/// E8 Join by link: the group's picture, name, how many are in it, what it is about, and what Join does · E8x a link that doesn't work.
class JoinLinkView extends StackedView<JoinLinkViewModel> {
  const JoinLinkView({super.key, required this.token});

  final String token;

  @override
  Widget builder(BuildContext context, JoinLinkViewModel m, Widget? child) {
    final notNow = OcButton(label: m.t('app.notNow'), kind: OcButtonKind.plain, onTap: m.close, expand: true);
    return OcPage(
      back: m.close,
      backLabel: m.t('app.back'),
      top: OcSpace.xxl,
      gap: OcSpace.l,
      actions: m.broken
          ? [OcButton(key: const Key('invite-chats'), label: m.t('app.backToChats'), onTap: m.toChats, expand: true)]
          : m.problem != null
              ? [OcButton(key: const Key('invite-retry'), label: m.t('mp.retry'), onTap: m.load, expand: true), notNow]
              : [OcButton(key: const Key('invite-join'), label: m.button, busy: m.isBusy, onTap: m.looking ? null : m.join, expand: true), notNow],
      children: m.room != null && !m.broken ? _group(context, m) : m.looking ? _coming(m) : _words(m),
    );
  }

  List<Widget> _group(BuildContext context, JoinLinkViewModel m) {
    final g = m.room!;
    return [
      OcGroupHead(
        key: const Key('invite-group'),
        picture: OcAvatar(name: g.name, gradient: g.gradient, photo: m.photo, size: 100),
        over: m.over,
        name: g.name,
        line: m.size,
        encrypted: g.e2ee ? m.t('e2ee.encryptedGroup') : null,
      ),
      if (g.description.isNotEmpty || g.rules.isNotEmpty) OcGroupWords(description: g.description, rules: g.rules, rulesTitle: m.roomText(g.kind, 'groups.rulesTitle')),
      if (m.what case final what?) OcInset(Text(what, key: const Key('invite-what'), textAlign: TextAlign.center, style: OcType.body.copyWith(height: 1.45, color: context.oc.inkSoft))),
    ];
  }

  /// the shape of what comes: a picture, a name, a line
  List<Widget> _coming(JoinLinkViewModel m) => [
        Center(
          child: OcSkeleton(
            key: const Key('invite-coming'),
            label: m.t('md.loading'),
            child: const Column(children: [
              OcSkeletonBox(width: 100, height: 100, circle: true),
              SizedBox(height: OcSpace.xl),
              OcSkeletonBox(width: 190, height: 24, radius: 12),
              SizedBox(height: OcSpace.m),
              OcSkeletonBox(width: 130),
            ]),
          ),
        ),
      ];

  List<Widget> _words(JoinLinkViewModel m) {
    final (icon, title, text) = m.broken
        ? (Icons.link_off_rounded, m.t('app.linkBroken'), m.t('app.linkBrokenBody'))
        : m.problem != null
            ? (Icons.wifi_off_rounded, m.problem!, null)
            : (Icons.group_add_outlined, m.t('app.joinByLink'), m.t('app.invited.noName'));
    return [Center(child: OcStatusIcon(icon: icon)), OcScreenTitle(center: true, title: title, intro: text)];
  }

  @override
  JoinLinkViewModel viewModelBuilder(BuildContext context) => JoinLinkViewModel(token: token);

  @override
  void onViewModelReady(JoinLinkViewModel viewModel) => viewModel.load();
}
