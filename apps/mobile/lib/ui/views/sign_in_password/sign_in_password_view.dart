import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'sign_in_password_viewmodel.dart';

/// A4p Two-step password.
class SignInPasswordView extends StackedView<SignInPasswordViewModel> {
  const SignInPasswordView({super.key});

  @override
  Widget builder(BuildContext context, SignInPasswordViewModel m, Widget? child) => AutofillGroup(
        child: OcPage(
          wrong: m.wrong,
          middle: true,
          art: OcBrandHeader(name: m.siteName),
          gap: OcSpace.l + 4,
          back: () => Navigator.of(context).maybePop(),
          backLabel: m.t('app.back'),
          children: [
            OcScreenTitle(hero: true, title: m.t('auth.twoStepTitle'), soft: m.t('auth.twoStepTitle.soft'), intro: m.t('auth.twoStepIntro')),
            OcArrive(index: 3, child: OcInset(OcTextField(
              controller: m.field('password'),
              label: m.t('auth.password'),
              help: m.hint,
              error: m.errors['password'],
              secret: true,
              showLabel: m.t('auth.showPassword'),
              hideLabel: m.t('auth.hidePassword'),
              action: TextInputAction.done,
              autofill: const [AutofillHints.password],
              autofocus: true,
              onSubmitted: (_) => m.submitPassword(),
            ))),
            // (once asked, when it goes stands where the question was)
            OcArrive(index: 4, child: OcInset(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              OcComing(child: m.info == null ? Align(alignment: Alignment.centerRight, child: OcTextLink(label: m.t('auth.twoStepForgot'), onTap: m.forgot)) : null),
              OcComing(child: m.info == null ? null : OcNotice(m.info!)),
            ]))),
            OcArrive(index: 5, child: OcInset(OcButton(label: m.t('auth.submitSignIn'), busy: m.isBusy, onTap: m.submitPassword, expand: true))),
          ],
        ),
      );

  @override
  SignInPasswordViewModel viewModelBuilder(BuildContext context) => SignInPasswordViewModel();
}
