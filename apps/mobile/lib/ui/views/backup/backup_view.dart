import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'backup_viewmodel.dart';

/// Settings → Chat backup. Work in progress is said in words on its button.
class BackupView extends StackedView<BackupViewModel> {
  const BackupView({super.key});

  @override
  Widget builder(BuildContext context, BackupViewModel m, Widget? child) => OcPage(
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        title: m.t('app.backup.title'),
        children: [
          if (m.linked) OcInset(OcNotice(kind: OcNoticeKind.info, text: m.t('app.devices.backupMain'))),
          if (!m.linked && !m.loaded && m.loadError == null) OcInset(OcSkeleton(label: m.t('md.loading'), child: const Column(children: [OcSkeletonBox(height: 132, radius: 20), SizedBox(height: OcSpace.l), OcSkeletonBox(height: OcShapes.buttonHeight, radius: OcShapes.buttonRadius)]))),
          if (!m.linked && !m.loaded && m.loadError != null) ...[
            OcInset(OcNotice(text: m.loadError!)),
            OcInset(OcButton(key: const Key('backup-retry'), label: m.t('mp.retry'), kind: OcButtonKind.soft, expand: true, onTap: m.load)),
          ],
          if (!m.linked && m.loaded)
            if (m.backup.on) ..._on(context, m) else if (m.remote != null) ..._found(context, m) else ..._off(context, m),
        ],
      );

  static Widget _card(List<Widget> rows) => OcInset(OcSurface(
        kind: OcSurfaceKind.card,
        radius: OcShapes.cardRadius,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)),
      ));

  static Widget _title(BuildContext context, String title, String text) => OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(title, style: OcType.title.copyWith(color: context.oc.ink))),
        const SizedBox(height: OcSpace.s),
        Text(text, style: OcType.body.copyWith(height: 1.45, color: context.oc.inkSoft)),
      ]));

  /// how it works, in three lines
  static Widget _how(BuildContext context, BackupViewModel m) {
    Widget line(IconData icon, String key) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 24, color: context.oc.action),
            const SizedBox(width: 14),
            Expanded(child: Text(m.t(key), style: OcType.body.copyWith(height: 1.4, color: context.oc.ink))),
          ]),
        );
    return _card([
      line(Icons.lock_outline_rounded, 'app.backup.howLock'),
      line(Icons.smartphone_rounded, 'app.backup.howPhone'),
      line(Icons.key_rounded, 'app.backup.forget'),
    ]);
  }

  List<Widget> _off(BuildContext context, BackupViewModel m) => [
        _title(context, m.t('app.backup.offTitle'), m.t('app.backup.offText')),
        _how(context, m),
        OcInset(OcButton(key: const Key('backup-on'), label: m.t('app.backup.turnOn'), expand: true, onTap: m.password)),
      ];

  List<Widget> _found(BuildContext context, BackupViewModel m) => [
        _title(context, m.t('app.backup.found'), m.t('app.backup.foundText')),
        OcInset(OcInfoCard(lines: [
          OcInfoLine(m.t('app.backup.last'), m.remoteAt),
          OcInfoLine(m.t('app.backup.size'), m.remoteSize),
          OcInfoLine(m.t('app.backup.messages'), m.remoteMessages),
        ])),
        OcInset(OcButton(key: const Key('backup-restore'), label: m.t('app.backup.restore'), expand: true, onTap: m.restore)),
        Center(child: OcButton(key: const Key('backup-again'), label: m.t('app.backup.newBackup'), kind: OcButtonKind.plain, onTap: m.startAgain)),
      ];

  List<Widget> _on(BuildContext context, BackupViewModel m) {
    final p = context.oc, busy = m.backup.working;
    return [
      OcInset(OcInfoCard(lines: [
        OcInfoLine(m.t('app.backup.last'), m.last),
        OcInfoLine(m.t('app.backup.size'), m.size),
        OcInfoLine(m.t('app.backup.messages'), m.messages),
      ])),
      OcInset(OcButton(key: const Key('backup-now'), label: m.t(busy ? 'app.backup.working' : 'app.backup.now'), kind: busy ? OcButtonKind.soft : OcButtonKind.main, expand: true, onTap: busy ? null : m.backUpNow)),
      _card([OcSwitchRow(key: const Key('backup-auto'), title: m.t('app.backup.auto'), hint: m.t('app.backup.autoHint'), value: m.backup.auto, onChanged: m.setAuto)]),
      _card([
        OcListRow(
          key: const Key('backup-password'),
          leading: Icon(Icons.key_rounded, color: p.action),
          title: m.t('app.backup.change'),
          trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
          onTap: busy ? null : m.password,
        ),
        OcListRow(key: const Key('backup-delete'), leading: Icon(Icons.delete_outline_rounded, color: p.bad), title: m.t('app.backup.delete'), danger: true, onTap: busy ? null : m.delete),
      ]),
      OcInset(Text(m.t('app.backup.forget'), style: OcType.meta.copyWith(height: 1.4, color: p.inkSoft))),
    ];
  }

  @override
  BackupViewModel viewModelBuilder(BuildContext context) => BackupViewModel();

  @override
  void onViewModelReady(BackupViewModel viewModel) => viewModel.load();
}
