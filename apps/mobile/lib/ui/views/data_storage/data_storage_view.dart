import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/space.dart';
import '../../../utils/format.dart';
import '../../common/oc_space_labels.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'data_storage_viewmodel.dart';

/// J11 Data and storage: the size used and what makes it up, the chats by size, temporary files with Clear, then
/// "Download automatically": photos, videos, documents.
class DataStorageView extends StackedView<DataStorageViewModel> {
  const DataStorageView({super.key});

  @override
  Widget builder(BuildContext context, DataStorageViewModel m, Widget? child) {
    final p = context.oc;
    Widget card(Widget child, {EdgeInsets padding = EdgeInsets.zero}) =>
        OcInset(OcSurface(kind: OcSurfaceKind.card, radius: OcShapes.cardRadius, padding: padding, child: child));
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.data.title'),
      children: [
        card(
          padding: const EdgeInsets.all(OcSpace.l),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: OcSpace.s, children: [
              Text(m.size, key: const Key('data-size'), style: OcType.score(40).copyWith(color: p.ink)),
              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(m.t('app.data.used'), style: OcType.meta.copyWith(color: p.inkSoft))),
            ]),
            const SizedBox(height: OcSpace.m),
            OcShareBar(parts: m.parts),
          ]),
        ),
        if (m.chats > 0)
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcSectionTitle(m.t('app.data.byChat')),
            for (final r in m.rooms) _chat(context, m, r),
            if (m.canShowAll)
              OcInset(OcButton(key: const Key('data-all'), label: m.t('app.data.showAll', {'n': m.chats}), kind: OcButtonKind.plain, onTap: m.showAll)),
          ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcSectionTitle(m.t('app.data.temp')),
          card(
            padding: const EdgeInsets.all(OcSpace.l),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(m.tempSize, key: const Key('data-temp'), style: OcType.heading.copyWith(color: p.ink)),
              const SizedBox(height: OcSpace.xs),
              Text(m.t('app.data.usedHint'), style: OcType.meta.copyWith(color: p.inkSoft)),
              const SizedBox(height: OcSpace.m),
              OcButton(key: const Key('data-clear'), label: m.t('app.data.clear'), kind: OcButtonKind.soft, busy: m.isBusy, expand: true, onTap: m.clear),
            ]),
          ),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcSectionTitle(m.t('app.data.auto')),
          card(Column(children: [
            for (final k in DataStorageViewModel.kinds) ...[
              if (k != DataStorageViewModel.kinds.first) Divider(height: 1, indent: 56, color: p.line),
              OcListRow(
                key: Key('data-${k.name}'),
                leading: Icon(OcSpaceLabels.icons[k], color: p.action),
                title: m.kindLabel(k),
                value: m.label(m.data.autoOf(k)),
                trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                onTap: () => m.pick(k),
              ),
            ],
          ])),
        ]),
      ],
    );
  }

  Widget _chat(BuildContext context, DataStorageViewModel m, OcRoomSpace r) {
    final p = context.oc, who = m.pictureOf(r.room);
    return OcListRow(
      key: Key('space-${r.room}'),
      leading: OcAvatar(name: who.name, gradient: who.gradient, photo: who.photo, size: 44),
      title: who.name,
      subtitle: m.detail(r),
      subtitleLines: 2,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(OcFormat.size(r.bytes), style: OcType.meta.copyWith(color: p.ink, fontWeight: FontWeight.w700)),
        Icon(Icons.chevron_right_rounded, color: p.inkSoft),
      ]),
      onTap: () => m.open(r),
    );
  }

  @override
  DataStorageViewModel viewModelBuilder(BuildContext context) => DataStorageViewModel();

  @override
  void onViewModelReady(DataStorageViewModel viewModel) => viewModel.load();
}
