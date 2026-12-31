import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'find_groups_viewmodel.dart';

/// Find channels / Find groups: public ones to join, searched by name.
class FindGroupsView extends StackedView<FindGroupsViewModel> {
  const FindGroupsView({super.key, this.channels = true});

  final bool channels;

  @override
  Widget builder(BuildContext context, FindGroupsViewModel m, Widget? child) {
    final list = m.found;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.title(),
      children: [
        if (!m.hasAny)
          Padding(
            padding: const EdgeInsets.only(top: OcSpace.xl),
            child: OcEmptyState(icon: channels ? Icons.campaign_outlined : Icons.groups_outlined, title: m.t(channels ? 'groups.noChannels' : 'groups.noGroups'), text: m.t(channels ? 'groups.noChannelsHow' : 'groups.noGroupsHow'), action: m.canCreate ? m.t(channels ? 'groups.newChannel' : 'groups.new') : null, onAction: m.create),
          )
        else ...[
          OcInset(OcSearchField(key: const Key('find-groups-search'), controller: m.query, hint: m.t('groups.findSearch'), onChanged: m.changed, clearLabel: m.t('app.search.clear'))),
          if (list.isEmpty)
            OcInset(Text(m.t('groups.findNoMatch'), style: OcType.meta.copyWith(color: context.oc.inkSoft)))
          else
            for (final g in list)
              OcListRow(
                key: Key('find-group-${g.id}'),
                leading: OcAvatar(name: g.name, gradient: g.gradient, photo: m.photo(g), size: 48),
                title: g.name,
                subtitle: m.line(g),
                trailing: Icon(Icons.chevron_right_rounded, color: context.oc.inkSoft),
                onTap: () => m.open(g),
              ),
        ],
      ],
    );
  }

  @override
  FindGroupsViewModel viewModelBuilder(BuildContext context) => FindGroupsViewModel(channels: channels);
}
