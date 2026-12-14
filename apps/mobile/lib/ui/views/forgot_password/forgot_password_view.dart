import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'forgot_password_viewmodel.dart';

/// A6 Forgot password.
class ForgotPasswordView extends StackedView<ForgotPasswordViewModel> {
  const ForgotPasswordView({super.key, this.email});

  final String? email;

  @override
  Widget builder(BuildContext context, ForgotPasswordViewModel m, Widget? child) => OcPage(
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        actions: [Center(child: OcTextLink(label: m.t('auth.backToSignIn'), onTap: () => Navigator.of(context).maybePop()))],
        children: [
          OcScreenTitle(title: m.t('auth.forgotTitle'), intro: m.t('auth.forgotIntro')),
          if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
          OcInset(Column(children: [
            OcTextField(
              controller: m.field('email'),
              label: m.t('auth.email'),
              error: m.errors['email'],
              keyboard: TextInputType.emailAddress,
              action: TextInputAction.next,
              autofill: const [AutofillHints.email],
            ),
            const SizedBox(height: OcSpace.m),
            OcTextField(controller: m.field('note'), label: m.t('auth.note'), hint: m.t('auth.notePlaceholder'), maxLines: 4, maxLength: 300),
          ])),
          OcInset(OcButton(label: m.t('auth.submitForgot'), busy: m.isBusy, onTap: m.send, expand: true)),
        ],
      );

  @override
  ForgotPasswordViewModel viewModelBuilder(BuildContext context) => ForgotPasswordViewModel(email: email);
}
