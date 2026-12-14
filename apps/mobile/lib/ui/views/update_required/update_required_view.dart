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
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 120,
                height: 120,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: p.action, borderRadius: OcShapes.r(30)),
                child: OcLogo(size: 64, bubble: p.onAction, marks: p.action, label: ''),
              ),
              Positioned(
                right: -10,
                top: -10,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: const Color(0xFFB8E2FF), shape: BoxShape.circle, border: Border.all(color: p.card, width: 3)),
                  child: const Icon(Icons.download_rounded, size: 20, color: Color(0xFF14202B)),
                ),
              ),
            ]),
          ),
          const SizedBox(height: OcSpace.l),
          OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(m.t('app.update.title'), style: OcType.title.copyWith(color: p.ink))),
            const SizedBox(height: OcSpace.s),
            Text(m.t('app.update.body'), style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.inkSoft)),
          ])),
        ],
      ),
    );
  }

  @override
  UpdateRequiredViewModel viewModelBuilder(BuildContext context) => UpdateRequiredViewModel(current: current);
}
