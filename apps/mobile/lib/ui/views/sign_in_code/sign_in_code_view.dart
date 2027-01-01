import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'sign_in_code_viewmodel.dart';

/// A4c Enter the code (by email, or shown on the device signed in now).
class SignInCodeView extends StackedView<SignInCodeViewModel> {
  const SignInCodeView({super.key});

  @override
  Widget builder(BuildContext context, SignInCodeViewModel m, Widget? child) => AutofillGroup(
        child: OcPage(
          wrong: m.wrong,
          middle: true,
          art: OcBrandHeader(name: m.siteName),
          gap: OcSpace.l + 4,
          back: m.otherEmail,
          backLabel: m.t('app.back'),
          actions: [Center(child: OcTextLink(label: m.t('auth.otherEmail'), muted: true, onTap: m.otherEmail))],
          children: [
            OcScreenTitle(hero: true, title: m.t('auth.codeTitle'), soft: m.t('auth.codeTitle.soft'), intro: m.intro),
            OcArrive(index: 3, child: OcInset(OcTextField(
              controller: m.field('code'),
              label: m.t('auth.code'),
              error: m.errors['code'],
              keyboard: TextInputType.number,
              action: TextInputAction.done,
              autofill: const [AutofillHints.oneTimeCode],
              maxLength: 6,
              autofocus: true,
              onChanged: m.typed,
              onSubmitted: (_) => m.verify(),
            ))),
            OcArrive(index: 4, child: OcInset(OcButton(label: m.t('auth.submitCode'), busy: m.isBusy, onTap: m.verify, expand: true))),
            OcArrive(index: 5, child: OcInset(Wrap(spacing: OcSpace.l, runSpacing: OcSpace.s, children: [
              OcTextLink(label: m.resendLabel, muted: m.resendIn > 0, onTap: m.resendIn > 0 ? null : m.resend),
              if (m.onOtherDevice) OcTextLink(label: m.t('auth.byEmail'), onTap: m.byEmail),
            ]))),
          ],
        ),
      );

  @override
  SignInCodeViewModel viewModelBuilder(BuildContext context) => SignInCodeViewModel();
}
