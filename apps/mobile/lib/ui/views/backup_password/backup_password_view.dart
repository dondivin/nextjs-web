import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'backup_password_viewmodel.dart';

/// Chat backup → the password (turn on, or change).
class BackupPasswordView extends StackedView<BackupPasswordViewModel> {
  const BackupPasswordView({super.key});

  @override
  Widget builder(BuildContext context, BackupPasswordViewModel m, Widget? child) {
    final p = context.oc;
    OcTextField secret(String name, String label, {bool first = false}) => OcTextField(
          key: Key('backup-$name'),
          controller: m.field(name),
          label: label,
          error: m.errors[name],
          secret: true,
          showLabel: m.t('auth.showPassword'),
          hideLabel: m.t('auth.hidePassword'),
          action: first ? TextInputAction.next : TextInputAction.done,
          autofill: const [AutofillHints.newPassword],
          autofocus: first,
          onSubmitted: first ? null : (_) => m.save(),
        );
    return AutofillGroup(
      child: OcPage(
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        title: m.t('app.backup.pwTitle'),
        children: [
          OcInset(Text(m.t('app.backup.pwIntro'), style: OcType.body.copyWith(height: 1.45, color: p.inkSoft))),
          OcInset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            secret('password', m.t(m.change ? 'app.twoStep.new' : 'auth.password'), first: true),
            const SizedBox(height: OcSpace.m),
            secret('repeat', m.t('app.twoStep.repeat')),
          ])),
          OcInset(OcNotice(text: m.t('app.backup.forget'), kind: OcNoticeKind.info, icon: Icons.key_rounded)),
          OcInset(OcButton(key: const Key('backup-save'), label: m.t(m.isBusy ? 'app.backup.working' : 'app.backup.save'), kind: m.isBusy ? OcButtonKind.soft : OcButtonKind.main, expand: true, onTap: m.isBusy ? null : m.save)),
        ],
      ),
    );
  }

  @override
  BackupPasswordViewModel viewModelBuilder(BuildContext context) => BackupPasswordViewModel();
}
