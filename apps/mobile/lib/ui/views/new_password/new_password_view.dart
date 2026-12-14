import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'new_password_viewmodel.dart';

/// A8 New password.
class NewPasswordView extends StackedView<NewPasswordViewModel> {
  const NewPasswordView({super.key});

  @override
  Widget builder(BuildContext context, NewPasswordViewModel m, Widget? child) => AutofillGroup(
        child: OcPage(
          back: () => Navigator.of(context).maybePop(),
          backLabel: m.t('app.back'),
          children: [
            OcScreenTitle(title: m.t('auth.reset.newTitle'), intro: m.t('auth.reset.newIntro', {'email': m.email})),
            if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
            OcInset(Column(children: [
              OcTextField(
                controller: m.field('password'),
                label: m.t('auth.reset.newPassword'),
                error: m.errors['password'],
                secret: true,
                showLabel: m.t('auth.showPassword'),
                hideLabel: m.t('auth.hidePassword'),
                action: TextInputAction.next,
                autofill: const [AutofillHints.newPassword],
              ),
              const SizedBox(height: OcSpace.m),
              OcTextField(
                controller: m.field('again'),
                label: m.t('app.newPassword.again'),
                error: m.errors['again'],
                secret: true,
                showLabel: m.t('auth.showPassword'),
                hideLabel: m.t('auth.hidePassword'),
                action: TextInputAction.done,
                onSubmitted: (_) => m.save(),
              ),
            ])),
            OcInset(ListenableBuilder(
              listenable: Listenable.merge([m.field('password'), m.field('again')]),
              builder: (_, _) => Column(children: [
                OcCheckRow(text: m.t('auth.passwordHint'), ok: m.longEnough),
                OcCheckRow(text: m.t('app.newPassword.match'), ok: m.same),
              ]),
            ), margin: 22),
            OcInset(OcButton(label: m.t('auth.reset.submit'), busy: m.isBusy, onTap: m.save, expand: true)),
          ],
        ),
      );

  @override
  NewPasswordViewModel viewModelBuilder(BuildContext context) => NewPasswordViewModel();
}
