import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'update_required_viewmodel.dart';

/// J12 Time for an update: the app icon with a download badge, why, and Update (the store); the version under it.
class UpdateRequiredView extends StackedView<UpdateRequiredViewModel> {
  const UpdateRequiredView({super.key, required this.current});

  final String current;

  @override
  Widget builder(BuildContext context, UpdateRequiredViewModel m, Widget? child) {
    final p = context.oc;
    return PopScope(
      canPop: false,
      child: OcPage(
        header: false,
        actions: [
          if (m.storeUrl != null) OcButton(key: const Key('update-go'), label: m.t('app.update.button'), expand: true, onTap: m.update),
          Center(child: Text(m.versionLine, style: OcType.meta.copyWith(color: p.inkSoft))),
        ],
        children: [
          const SizedBox(height: 96),
          Center(
            // (the app's own icon, as on the phone)
            child: Container(
              width: 120,
              height: 120,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.action, borderRadius: OcShapes.r(30)),
              child: OcLogo(size: 64, bubble: p.onAction, marks: p.action, label: ''),
            ),
          ),
          const SizedBox(height: OcSpace.l),
          OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(m.t('app.update.title'), style: OcType.title.copyWith(color: p.ink))),
            const SizedBox(height: OcSpace.s),
            Text(m.t('app.update.what'), style: OcType.body.copyWith(color: p.inkSoft)),
          ])),
        ],
      ),
    );
  }

  @override
  UpdateRequiredViewModel viewModelBuilder(BuildContext context) => UpdateRequiredViewModel(current: current);
}
