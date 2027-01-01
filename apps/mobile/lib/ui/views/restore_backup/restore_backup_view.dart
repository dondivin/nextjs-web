import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'restore_backup_viewmodel.dart';

/// Restore chats from the backup, with its password.
class RestoreBackupView extends StackedView<RestoreBackupViewModel> {
  const RestoreBackupView({super.key, this.start = false});

  /// right after signing in: no way back, "Not now" instead
  final bool start;

  @override
  Widget builder(BuildContext context, RestoreBackupViewModel m, Widget? child) {
    final p = context.oc, done = m.restored != null;
    Widget words(String title, String text) => OcInset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, liveRegion: done, child: Text(title, style: OcType.big.copyWith(color: p.ink))),
          const SizedBox(height: OcSpace.s),
          Text(text, style: OcType.body.copyWith(height: 1.45, color: p.inkSoft)),
        ]));
    return PopScope(
      canPop: !m.isBusy,
      child: OcPage(
        wrong: m.wrong,
        back: start || m.isBusy ? null : () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        children: done
            ? [
                OcInset(Align(alignment: Alignment.centerLeft, child: OcPlop(child: Icon(Icons.check_circle_outline_rounded, size: 40, color: p.ok)))),
                words(m.t('app.backup.done'), m.doneText),
                OcInset(OcButton(key: const Key('restore-done'), label: m.t(start ? 'app.backup.open' : 'app.backup.ok'), expand: true, onTap: m.leave)),
              ]
            : [
                words(m.t('app.backup.restore'), '${m.t('app.backup.restoreIntro')} ${m.about}'),
                OcInset(OcTextField(
                  key: const Key('restore-password'),
                  controller: m.field('password'),
                  label: m.t('app.backup.pwTitle'),
                  error: m.errors['password'],
                  secret: true,
                  showLabel: m.t('auth.showPassword'),
                  hideLabel: m.t('auth.hidePassword'),
                  action: TextInputAction.done,
                  autofill: const [AutofillHints.password],
                  onSubmitted: (_) => m.restore(),
                )),
                OcInset(OcButton(key: const Key('restore-go'), label: m.t(m.isBusy ? 'app.backup.restoring' : 'app.backup.restore'), kind: m.isBusy ? OcButtonKind.soft : OcButtonKind.main, expand: true, onTap: m.isBusy ? null : m.restore)),
                if (start && !m.isBusy) ...[
                  Center(child: OcButton(key: const Key('restore-skip'), label: m.t('app.backup.skip'), kind: OcButtonKind.plain, onTap: m.leave)),
                  OcInset(Text(m.t('app.backup.skipHint'), textAlign: TextAlign.center, style: OcType.meta.copyWith(height: 1.4, color: p.inkSoft))),
                ],
              ],
      ),
    );
  }

  @override
  RestoreBackupViewModel viewModelBuilder(BuildContext context) => RestoreBackupViewModel(start: start);
}
