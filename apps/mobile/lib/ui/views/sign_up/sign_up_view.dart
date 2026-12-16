import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/config_service.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'sign_up_viewmodel.dart';

/// A5 Create account · A5e errors (after the code, for a new email).
class SignUpView extends StackedView<SignUpViewModel> {
  const SignUpView({super.key});

  @override
  Widget builder(BuildContext context, SignUpViewModel m, Widget? child) => AutofillGroup(
        child: OcPage(
          middle: true,
          art: OcBrandHeader(name: m.siteName),
          gap: OcSpace.l + 4,
          back: () => Navigator.of(context).maybePop(),
          backLabel: m.t('app.back'),
          children: [
            OcScreenTitle(hero: true, title: m.t('auth.newAccountTitle'), soft: m.t('auth.newAccountTitle.soft'), intro: m.t('auth.newAccountIntro', {'email': m.email})),
            OcArrive(index: 3, child: OcInset(Row(children: [
              ListenableBuilder(listenable: m.field('name'), builder: (_, _) => OcAvatar(name: m.name, gradient: m.gradient, size: 64)),
              const SizedBox(width: OcSpace.l),
              Flexible(child: OcButton(label: m.t('auth.avatar.shuffle'), icon: Icons.shuffle_rounded, kind: OcButtonKind.soft, onTap: m.shuffle)),
            ]))),
            OcArrive(index: 4, child: OcInset(Column(children: [
              OcTextField(
                controller: m.field('name'),
                label: m.t('auth.username'),
                error: m.errors['name'],
                maxLength: 24,
                action: TextInputAction.done,
                autofill: const [AutofillHints.newUsername],
              ),
            ]))),
            OcArrive(index: 5, child: OcInset(OcCheckbox(
              value: m.agreed,
              onChanged: m.setAgreed,
              label: m.t('rules.agree'),
              error: m.errors['agree'],
              trailing: OcTextLink(label: ConfigService.plain(m.raw('rules.title')), onTap: m.rules),
            ))),
            OcArrive(index: 6, child: OcInset(OcButton(label: m.t('auth.submitSignUp'), busy: m.isBusy, onTap: m.create, expand: true))),
          ],
        ),
      );

  @override
  SignUpViewModel viewModelBuilder(BuildContext context) => SignUpViewModel();
}
