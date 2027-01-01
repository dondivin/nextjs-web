import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'two_step_viewmodel.dart';

/// J10b Two-step password (on / change / off), in the A4p look.
class TwoStepView extends StackedView<TwoStepViewModel> {
  const TwoStepView({super.key});

  @override
  Widget builder(BuildContext context, TwoStepViewModel m, Widget? child) {
    OcTextField secret(String name, String label, {bool first = false, TextInputAction action = TextInputAction.next}) => OcTextField(
          key: Key('two-step-$name'),
          controller: m.field(name),
          label: label,
          error: m.errors[name],
          secret: true,
          showLabel: m.t('auth.showPassword'),
          hideLabel: m.t('auth.hidePassword'),
          action: action,
          autofill: name == 'current' ? const [AutofillHints.password] : const [AutofillHints.newPassword],
          autofocus: first,
        );
    return AutofillGroup(
      child: OcPage(
        wrong: m.wrong,
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        children: [
          OcScreenTitle(title: m.t(m.on ? 'app.twoStep.titleChange' : 'app.twoStep.titleOn'), intro: m.t('app.twoStep.intro')),
          OcInset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (m.on) ...[secret('current', m.t('app.twoStep.current'), first: true), const SizedBox(height: OcSpace.m)],
            secret('password', m.t(m.on ? 'app.twoStep.new' : 'auth.password'), first: !m.on),
            const SizedBox(height: OcSpace.m),
            secret('repeat', m.t('app.twoStep.repeat')),
            const SizedBox(height: OcSpace.m),
            OcTextField(
              key: const Key('two-step-hint'),
              controller: m.field('hint'),
              label: m.t('app.twoStep.hint'),
              error: m.errors['hint'],
              action: TextInputAction.done,
              onSubmitted: (_) => m.save(),
            ),
          ])),
          OcInset(OcButton(key: const Key('two-step-save'), label: m.t('app.twoStep.save'), busy: m.isBusy, onTap: m.save, expand: true)),
          if (m.on) Center(child: OcButton(key: const Key('two-step-off'), label: m.t('app.twoStep.off'), kind: OcButtonKind.plain, onTap: m.turnOff)),
          const SizedBox(height: OcSpace.xl),
        ],
      ),
    );
  }

  @override
  TwoStepViewModel viewModelBuilder(BuildContext context) => TwoStepViewModel();
}
