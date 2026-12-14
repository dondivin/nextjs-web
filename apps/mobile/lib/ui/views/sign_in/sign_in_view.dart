import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'sign_in_viewmodel.dart';

/// A4 Sign in · A4e errors.
class SignInView extends StackedView<SignInViewModel> {
  const SignInView({super.key});

  @override
  Widget builder(BuildContext context, SignInViewModel m, Widget? child) => AutofillGroup(
        child: OcPage(
          back: () => Navigator.of(context).maybePop(),
          backLabel: m.t('app.back'),
          actions: [Center(child: OcTextLink(label: m.t('auth.toSignUp'), onTap: m.signUp))],
          children: [
            OcScreenTitle(title: m.t('app.signInTitle'), intro: m.t('auth.signInIntro')),
            if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
            OcInset(Column(children: [
              OcTextField(
                controller: m.field('email'),
                label: m.t('auth.email'),
                error: m.errors['email'],
                keyboard: TextInputType.emailAddress,
                action: TextInputAction.next,
                autofill: const [AutofillHints.email, AutofillHints.username],
              ),
              const SizedBox(height: OcSpace.m),
              OcTextField(
                controller: m.field('password'),
                label: m.t('auth.password'),
                error: m.errors['password'],
                secret: true,
                showLabel: m.t('auth.showPassword'),
                hideLabel: m.t('auth.hidePassword'),
                action: TextInputAction.done,
                autofill: const [AutofillHints.password],
                onSubmitted: (_) => m.signIn(),
              ),
            ])),
            OcInset(Align(alignment: Alignment.centerRight, child: OcTextLink(label: m.t('auth.forgot'), onTap: m.forgot))),
            OcInset(OcButton(label: m.t('auth.submitSignIn'), busy: m.isBusy, onTap: m.signIn, expand: true)),
          ],
        ),
      );

  @override
  SignInViewModel viewModelBuilder(BuildContext context) => SignInViewModel();
}
