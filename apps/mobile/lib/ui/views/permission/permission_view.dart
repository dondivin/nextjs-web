import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/permission_service.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'permission_viewmodel.dart';

/// J6 Permission primer ("Never miss a goal" + three ticks + Allow / Not now) and denied ("Microphone is off for
/// TalkBie" + Open Settings, Find TalkBie, Turn on Microphone + Open Settings / Not now).
class PermissionView extends StackedView<PermissionViewModel> {
  const PermissionView({super.key, required this.kind, this.denied = false});

  final OcPermission kind;
  final bool denied;

  static IconData iconOf(OcPermission k, {bool off = false}) => switch (k) {
        OcPermission.camera => off ? Icons.no_photography_outlined : Icons.photo_camera_outlined,
        OcPermission.microphone => off ? Icons.mic_off_outlined : Icons.mic_none_rounded,
        OcPermission.photos => off ? Icons.hide_image_outlined : Icons.photo_library_outlined,
        OcPermission.notifications => off ? Icons.notifications_off_outlined : Icons.notifications_none_rounded,
        OcPermission.location => off ? Icons.location_off_outlined : Icons.location_on_outlined,
        OcPermission.speech => off ? Icons.subtitles_off_outlined : Icons.subtitles_outlined,
      };

  @override
  Widget builder(BuildContext context, PermissionViewModel m, Widget? child) {
    final p = context.oc;
    final steps = [m.t('app.perm.step1'), m.t('app.perm.step2'), m.text('step3')];
    return OcPage(
      back: m.notNow,
      backLabel: m.t('app.back'),
      actions: [
        OcButton(key: const Key('perm-main'), label: denied ? m.t('app.perm.openSettings') : m.text('allow'), busy: m.isBusy, expand: true, onTap: denied ? m.openSettings : m.allow),
        OcButton(key: const Key('perm-later'), label: m.t('app.perm.notNow'), kind: OcButtonKind.plain, expand: true, onTap: m.notNow),
      ],
      children: [
        const SizedBox(height: OcSpace.xl),
        Center(child: OcStatusIcon(icon: iconOf(kind, off: denied), waiting: !denied)),
        OcInset(Column(crossAxisAlignment: denied ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(denied ? m.text('offTitle') : m.text('title'), textAlign: denied ? TextAlign.center : TextAlign.start, style: OcType.title.copyWith(color: p.ink))),
          const SizedBox(height: OcSpace.s),
          Text(denied ? m.text('offBody') : m.text('body'), textAlign: denied ? TextAlign.center : TextAlign.start, style: OcType.body.copyWith(color: p.inkSoft)),
        ])),
        if (!denied)
          OcInset(Column(children: [
            for (final x in m.points)
              Padding(
                padding: const EdgeInsets.only(bottom: OcSpace.s),
                child: Row(children: [
                  Icon(Icons.check_rounded, size: 20, color: p.action),
                  const SizedBox(width: OcSpace.s),
                  Expanded(child: Text(x, style: OcType.body.copyWith(color: p.ink))),
                ]),
              ),
          ]))
        else
          OcInset(OcSurface(
            kind: OcSurfaceKind.card,
            radius: OcShapes.cardRadius,
            padding: const EdgeInsets.all(OcSpace.l),
            child: Column(children: [
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    SizedBox(width: 28, child: Text('${i + 1}', style: OcType.score(20).copyWith(color: p.action))),
                    Expanded(child: Text(steps[i], style: OcType.body.copyWith(color: p.ink))),
                  ]),
                ),
            ]),
          )),
      ],
    );
  }

  @override
  PermissionViewModel viewModelBuilder(BuildContext context) => PermissionViewModel(kind: kind, denied: denied);
}
