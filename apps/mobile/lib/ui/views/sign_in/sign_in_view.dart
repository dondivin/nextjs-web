import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'sign_in_viewmodel.dart';

/// A4 Sign in · A4e errors: the email; a code comes next.
class SignInView extends StackedView<SignInViewModel> {
  const SignInView({super.key});

  @override
  Widget builder(BuildContext context, SignInViewModel m, Widget? child) => AutofillGroup(
        child: OcPage(
          wrong: m.wrong,
          middle: true,
          art: OcBrandHeader(name: m.siteName),
          gap: OcSpace.l + 4,
          back: () => Navigator.of(context).maybePop(),
          backLabel: m.t('app.back'),
          children: [
            OcScreenTitle(
              hero: true,
              title: m.t('app.signInTitle'),
              soft: m.t('app.signInTitle.soft'),
              intro: m.t('auth.emailIntro'),
            ),
            OcArrive(index: 3, child: OcInset(OcTextField(
              controller: m.field('email'),
              label: m.t('auth.email'),
              error: m.errors['email'],
              keyboard: TextInputType.emailAddress,
              action: TextInputAction.done,
              autofill: const [AutofillHints.email, AutofillHints.username],
              autofocus: true,
              onSubmitted: (_) => m.sendCode(),
            ))),
            OcArrive(index: 4, child: OcInset(OcButton(label: m.t('auth.sendCode'), busy: m.isBusy, onTap: m.sendCode, expand: true))),
          ],
        ),
      );

  @override
  SignInViewModel viewModelBuilder(BuildContext context) => SignInViewModel();
}
