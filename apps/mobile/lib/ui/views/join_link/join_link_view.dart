import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'join_link_viewmodel.dart';

/// E8 Join by link · E8x invite link that doesn't work.
class JoinLinkView extends StackedView<JoinLinkViewModel> {
  const JoinLinkView({super.key, required this.token});

  final String token;

  @override
  Widget builder(BuildContext context, JoinLinkViewModel m, Widget? child) => OcPage(
        back: m.toChats,
        backLabel: m.t('app.back'),
        top: 80,
        gap: OcSpace.l,
        actions: m.broken
            ? [OcButton(label: m.t('chat.searchRooms'), onTap: m.search, expand: true), OcButton(label: m.t('app.backToChats'), kind: OcButtonKind.plain, onTap: m.toChats, expand: true)]
            : [
                OcButton(label: m.signedIn ? m.t('groups.join') : m.t('auth.submitSignIn'), busy: m.isBusy, onTap: m.join, expand: true),
                OcButton(label: m.t('app.notNow'), kind: OcButtonKind.plain, onTap: m.toChats, expand: true),
              ],
        children: [
          Center(child: OcStatusIcon(icon: m.broken ? Icons.link_off_rounded : Icons.group_add_outlined)),
          OcScreenTitle(
            center: true,
            title: m.broken ? m.t('app.linkBroken') : m.t('app.joinByLink'),
            intro: m.broken ? m.t('app.linkBrokenBody') : (m.signedIn ? null : m.t('rooms.joinSignIn')),
          ),
        ],
      );

  @override
  JoinLinkViewModel viewModelBuilder(BuildContext context) => JoinLinkViewModel(token: token);
}
