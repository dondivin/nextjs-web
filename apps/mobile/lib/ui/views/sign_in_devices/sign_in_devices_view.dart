import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'sign_in_devices_viewmodel.dart';

/// "Use TalkBie on both?": my main phone is signed in and this one is new.
class SignInDevicesView extends StackedView<SignInDevicesViewModel> {
  const SignInDevicesView({super.key});

  @override
  Widget builder(BuildContext context, SignInDevicesViewModel m, Widget? child) {
    final p = context.oc;
    Widget line(IconData icon, String title, String text) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 26, color: p.action),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: OcType.row.copyWith(color: p.ink)),
                const SizedBox(height: 2),
                Text(text, style: OcType.body.copyWith(height: 1.4, color: p.inkSoft)),
              ]),
            ),
          ]),
        );
    return OcPage(
      wrong: m.wrong,
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      top: OcSpace.l,
      actions: [
        if (m.bothOk) OcButton(key: const Key('devices-both'), label: m.t('app.devices.both'), busy: m.choosing == true, expand: true, onTap: () => m.choose(true)),
        OcButton(
          key: const Key('devices-only'),
          label: m.t('app.devices.only'),
          kind: m.bothOk ? OcButtonKind.soft : OcButtonKind.main,
          busy: m.choosing == false,
          expand: true,
          onTap: () => m.choose(false),
        ),
      ],
      children: [
        OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(m.t(m.bothOk ? 'app.devices.pickTitle' : 'app.devices.tooManyTitle'), style: OcType.title.copyWith(color: p.ink))),
          const SizedBox(height: OcSpace.s),
          OcRichText(
            m.bothOk ? m.raw('app.devices.pickText', {'device': m.main}) : m.raw('app.devices.tooMany', {'n': m.max}),
            style: OcType.body.copyWith(height: 1.45, color: p.inkSoft),
          ),
        ])),
        OcInset(OcSurface(
          kind: OcSurfaceKind.card,
          radius: OcShapes.cardRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              if (m.bothOk) line(Icons.devices_rounded, m.t('app.devices.both'), m.t('app.devices.bothText')),
              line(Icons.smartphone_rounded, m.t('app.devices.only'), m.t('app.devices.onlyText')),
            ]),
          ),
        )),
      ],
    );
  }

  @override
  SignInDevicesViewModel viewModelBuilder(BuildContext context) => SignInDevicesViewModel();
}
