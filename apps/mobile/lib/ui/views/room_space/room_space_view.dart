import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../utils/format.dart';
import '../../common/oc_space_labels.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'room_space_viewmodel.dart';

/// J11 A chat's storage: its size, each kind of file with a tick, and "Free up".
class RoomSpaceView extends StackedView<RoomSpaceViewModel> {
  const RoomSpaceView({super.key, required this.room});

  /// the server's room id
  final String room;

  @override
  Widget builder(BuildContext context, RoomSpaceViewModel m, Widget? child) {
    final p = context.oc, s = m.space, hint = OcType.meta.copyWith(color: p.inkSoft);
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.data.title'),
      about: m.title,
      actions: [
        if (m.files.isNotEmpty)
          OcButton(
            key: const Key('space-free'),
            label: m.free == 0 ? m.t('app.data.freeNone') : m.t('app.data.free', {'size': OcFormat.size(m.free)}),
            expand: true,
            busy: m.isBusy,
            onTap: m.free == 0 ? null : m.freeUp,
          ),
      ],
      children: [
        OcInset(Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: OcSpace.s, children: [
          OcChange(value: m.size, alignment: AlignmentDirectional.bottomStart, child: Text(m.size, key: const Key('space-size'), style: OcType.score(40).copyWith(color: p.ink))),
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(m.t('app.data.inChat'), style: hint)),
        ])),
        if (s != null)
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: OcShapes.cardRadius,
            padding: const EdgeInsets.symmetric(vertical: OcSpace.xs),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (k, x) in m.files)
                Semantics(
                  checked: m.picked.contains(k),
                  child: OcListRow(
                    key: Key('kind-${k.name}'),
                    leading: Icon(OcSpaceLabels.icons[k], color: p.action),
                    title: m.kindLabel(k),
                    subtitle: '${OcFormat.size(x.bytes)} · ${x.count}',
                    trailing: OcMark(m.picked.contains(k)),
                    onTap: () => m.toggle(k),
                  ),
                ),
              OcListRow(leading: Icon(Icons.chat_bubble_outline_rounded, color: p.action), title: m.t('app.data.messages'), subtitle: OcFormat.size(s.text)),
              if (s.waiting > 0) OcListRow(leading: Icon(Icons.schedule_rounded, color: p.action), title: m.t('app.data.waiting'), subtitle: OcFormat.size(s.waiting)),
            ]),
          )),
        if (s != null)
          OcInset(Text(
            [
              m.t(m.files.isEmpty ? 'app.data.noFiles' : 'app.data.freeHint'),
              if (m.stays > 0) m.t('app.data.stays', {'size': OcFormat.size(m.stays)}),
            ].join(' '),
            style: hint,
          )),
      ],
    );
  }

  @override
  RoomSpaceViewModel viewModelBuilder(BuildContext context) => RoomSpaceViewModel(room: room);

  @override
  void onViewModelReady(RoomSpaceViewModel viewModel) => viewModel.load();
}
