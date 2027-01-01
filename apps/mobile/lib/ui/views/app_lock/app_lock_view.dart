import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../constants/oc_brand.dart' as brand;
import '../../../services/app_lock_service.dart';
import '../../../services/phone_lock.dart';
import '../../../services/page_note_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// Settings → App lock: on / off (the phone checks first), and how soon it locks.
class AppLockViewModel extends ReactiveViewModel with OcTexts {
  final lock = locator<AppLockService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [lock];

  Future<void> toggle(bool on) async {
    final r = await (on ? lock.turnOn() : lock.turnOff());
    if (on && r == OcUnlock.noPhoneLock) locator<PageNoteService>().say(t('app.lock.needPhone'));
  }
}

class AppLockView extends StackedView<AppLockViewModel> {
  const AppLockView({super.key});

  @override
  Widget builder(BuildContext context, AppLockViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.lock.title'),
      gap: OcSpace.s,
      children: [
        Column(children: [
          OcInset(
            OcSurface(
              kind: OcSurfaceKind.card,
              radius: 22,
              child: OcSwitchRow(title: m.t('app.lock.use', {'name': brand.OcBrand.name}), hint: m.t('app.lock.useHint', {'name': brand.OcBrand.name}), value: m.lock.on, onChanged: m.toggle),
            ),
          ),
          OcComing(
            child: !m.lock.on
                ? null
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: OcSpace.l + OcSpace.s),
                    OcInset(Text(m.t('app.lock.when'), style: OcType.body.copyWith(color: p.inkSoft))),
                    for (final a in OcLockAfter.values) ...[
                      const SizedBox(height: OcSpace.s),
                      OcInset(OcChoiceCard(title: m.t('app.lock.after${a.minutes}'), selected: m.lock.after == a, onTap: () => m.lock.setAfter(a))),
                    ],
                  ]),
          ),
        ]),
        OcInset(Text(m.t('app.lock.note'), style: OcType.meta.copyWith(color: p.inkSoft))),
      ],
    );
  }

  @override
  AppLockViewModel viewModelBuilder(BuildContext context) => AppLockViewModel();
}
