import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/config_service.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'sign_up_viewmodel.dart';

/// A5 Create account · A5e errors.
class SignUpView extends StackedView<SignUpViewModel> {
  const SignUpView({super.key});

  @override
  Widget builder(BuildContext context, SignUpViewModel m, Widget? child) => AutofillGroup(
        child: OcPage(
          back: () => Navigator.of(context).maybePop(),
          backLabel: m.t('app.back'),
          actions: [Center(child: OcTextLink(label: m.t('auth.toSignIn'), onTap: m.signIn))],
          children: [
            OcScreenTitle(title: m.t('auth.signUpTitle'), intro: m.t('auth.signUpIntro2')),
            if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
            OcInset(Row(children: [
              ListenableBuilder(listenable: m.field('name'), builder: (_, _) => OcAvatar(name: m.name, gradient: m.gradient, size: 64)),
              const SizedBox(width: OcSpace.l),
              Flexible(child: OcButton(label: m.t('auth.avatar.shuffle'), icon: Icons.shuffle_rounded, kind: OcButtonKind.soft, onTap: m.shuffle)),
            ])),
            OcInset(Column(children: [
              OcTextField(
                controller: m.field('name'),
                label: m.t('auth.username'),
                error: m.errors['name'],
                maxLength: 24,
                action: TextInputAction.next,
                autofill: const [AutofillHints.newUsername],
              ),
              const SizedBox(height: OcSpace.m),
              OcTextField(
                controller: m.field('email'),
                label: m.t('auth.email'),
                error: m.errors['email'],
                keyboard: TextInputType.emailAddress,
                action: TextInputAction.next,
                autofill: const [AutofillHints.email],
              ),
              const SizedBox(height: OcSpace.m),
              OcTextField(
                controller: m.field('password'),
                label: m.t('auth.password'),
                help: m.t('auth.passwordHint'),
                error: m.errors['password'],
                secret: true,
                showLabel: m.t('auth.showPassword'),
                hideLabel: m.t('auth.hidePassword'),
                action: TextInputAction.done,
                autofill: const [AutofillHints.newPassword],
              ),
            ])),
            OcInset(OcCheckbox(
              value: m.agreed,
              onChanged: m.setAgreed,
              label: m.t('rules.agree'),
              error: m.errors['agree'],
              trailing: OcTextLink(label: ConfigService.plain(m.raw('rules.title')), onTap: m.rules),
            )),
            OcInset(OcButton(label: m.t('auth.submitSignUp'), busy: m.isBusy, onTap: m.create, expand: true)),
          ],
        ),
      );

  @override
  SignUpViewModel viewModelBuilder(BuildContext context) => SignUpViewModel();
}
