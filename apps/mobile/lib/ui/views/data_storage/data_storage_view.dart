import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'data_storage_viewmodel.dart';

/// J11 Data and storage: the size used with Clear, then "Download automatically · Photos".
class DataStorageView extends StackedView<DataStorageViewModel> {
  const DataStorageView({super.key});

  @override
  Widget builder(BuildContext context, DataStorageViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.data.title'),
      children: [
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: OcShapes.cardRadius,
          padding: const EdgeInsets.all(OcSpace.l),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: OcSpace.s, children: [
              Text(m.size, style: OcType.score(40).copyWith(color: p.ink)),
              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(m.t('app.data.used'), style: OcType.meta.copyWith(color: p.inkSoft))),
            ]),
            const SizedBox(height: OcSpace.xs),
            Text(m.t('app.data.usedHint'), style: OcType.meta.copyWith(color: p.inkSoft)),
            const SizedBox(height: OcSpace.m),
            OcButton(key: const Key('data-clear'), label: m.t('app.data.clear'), kind: OcButtonKind.soft, busy: m.isBusy, expand: true, onTap: m.clear),
          ]),
        )),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OcSectionTitle(m.t('app.data.auto')),
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: OcShapes.cardRadius,
            child: OcListRow(
              key: const Key('data-photos'),
              leading: Icon(Icons.photo_outlined, color: p.ink),
              title: m.t('app.data.photos'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: Text(m.label(m.data.photos), maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: p.inkSoft)),
                ),
                Icon(Icons.chevron_right_rounded, color: p.inkSoft),
              ]),
              onTap: m.pickPhotos,
            ),
          )),
        ]),
      ],
    );
  }

  @override
  DataStorageViewModel viewModelBuilder(BuildContext context) => DataStorageViewModel();

  @override
  void onViewModelReady(DataStorageViewModel viewModel) => viewModel.load();
}
