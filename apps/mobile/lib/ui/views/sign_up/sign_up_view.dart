import 'dart:typed_data';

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
          wrong: m.wrong,
          middle: true,
          art: OcBrandHeader(name: m.siteName),
          gap: OcSpace.l + 4,
          back: () => Navigator.of(context).maybePop(),
          backLabel: m.t('app.back'),
          children: [
            OcScreenTitle(hero: true, title: m.t('auth.newAccountTitle'), soft: m.t('auth.newAccountTitle.soft'), intro: m.t('auth.newAccountIntro', {'email': m.email})),
            OcArrive(index: 3, child: OcInset(Row(children: [
              ListenableBuilder(
                listenable: m.field('name'),
                builder: (_, _) => m.photo == null
                    ? OcAvatar(name: m.name, gradient: m.gradient, size: 64)
                    : ClipOval(child: Image.memory(Uint8List.fromList(m.photo!.bytes), width: 64, height: 64, fit: BoxFit.cover)),
              ),
              const SizedBox(width: OcSpace.l),
              Flexible(
                child: Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, children: [
                  OcButton(
                    key: const Key('signup-photo'),
                    label: m.t(m.photo == null ? 'profile.addPhoto' : 'profile.changePhoto'),
                    icon: Icons.photo_camera_outlined,
                    kind: OcButtonKind.soft,
                    onTap: m.pickPhoto,
                  ),
                  if (m.photo == null)
                    OcButton(label: m.t('auth.avatar.shuffle'), icon: Icons.shuffle_rounded, kind: OcButtonKind.plain, onTap: m.shuffle)
                  else
                    OcButton(label: m.t('app.removePhoto'), kind: OcButtonKind.plain, onTap: m.dropPhoto),
                ]),
              ),
            ]))),
            OcArrive(index: 4, child: OcInset(Column(children: [
              OcTextField(
                controller: m.field('name'),
                label: m.t('auth.username'),
                error: m.errors['name'],
                maxLength: 24,
                action: TextInputAction.done,
                autofill: const [AutofillHints.name],
              ),
              const SizedBox(height: OcSpace.m),
              OcUsernameField(
                controller: m.field('username'),
                label: m.t('profile.username'),
                help: m.t('profile.usernameHint'),
                error: m.errors['username'],
                shuffleLabel: m.t('profile.usernameShuffle'),
                onShuffle: m.suggest,
              ),
              const SizedBox(height: OcSpace.m),
              OcTextField(
                key: const Key('about'),
                controller: m.field('about'),
                label: m.t('profile.about'),
                hint: m.t('profile.aboutHint'),
                maxLength: 140,
                maxLines: 3,
              ),
            ]))),
            OcArrive(index: 5, child: OcInset(OcCheckbox(
              value: m.agreed,
              onChanged: m.setAgreed,
              label: m.t('terms.agree'),
              error: m.errors['agree'],
              trailing: Wrap(spacing: OcSpace.l, children: [
                OcTextLink(label: ConfigService.plain(m.raw('terms.title')), onTap: m.terms),
                OcTextLink(label: m.t('app.privacyPolicy'), onTap: m.privacyPolicy),
              ]),
            ))),
            OcArrive(index: 6, child: OcInset(OcButton(label: m.t('auth.submitSignUp'), busy: m.isBusy, onTap: m.create, expand: true))),
          ],
        ),
      );

  @override
  SignUpViewModel viewModelBuilder(BuildContext context) => SignUpViewModel();
}
