import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_type.dart';
import '../../common/theme/oc_tokens.dart';
import '../../widgets/common/widgets.dart';
import 'edit_profile_viewmodel.dart';

/// F2 Edit profile.
class EditProfileView extends StackedView<EditProfileViewModel> {
  const EditProfileView({super.key});

  @override
  Widget builder(BuildContext context, EditProfileViewModel m, Widget? child) => OcPage(
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        title: m.t('auth.profileTitle'),
        actions: [OcButton(label: m.t('auth.saveProfile'), busy: m.isBusy, onTap: m.save, expand: true)],
        children: [
          Center(
            child: Stack(clipBehavior: Clip.none, children: [
              ListenableBuilder(listenable: m.field('name'), builder: (_, _) => OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 96)),
              if (m.photoBusy) const Positioned.fill(child: Center(child: CircularProgressIndicator.adaptive())),
            ]),
          ),
          Center(
            child: Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, alignment: WrapAlignment.center, children: [
              OcButton(
                key: const Key('profile-photo'),
                label: m.t(m.photo == null ? 'profile.addPhoto' : 'profile.changePhoto'),
                icon: Icons.photo_camera_outlined,
                kind: OcButtonKind.soft,
                onTap: m.photoBusy ? null : m.pickPhoto,
              ),
              if (m.photo == null) OcButton(label: m.t('auth.avatar.shuffle'), icon: Icons.shuffle_rounded, kind: OcButtonKind.plain, onTap: m.shuffle),
              if (m.photo != null) OcButton(label: m.t('app.removePhoto'), kind: OcButtonKind.plain, onTap: m.dropPhoto),
            ]),
          ),
          OcInset(Text(m.t('auth.profileIntro'), textAlign: TextAlign.center, style: OcType.body.copyWith(color: context.oc.inkSoft))),
          OcInset(OcTextField(controller: m.field('name'), label: m.t('auth.username'), error: m.errors['name'], maxLength: 24)),
          OcInset(OcUsernameField(
            controller: m.field('username'),
            label: m.t('profile.username'),
            help: m.t('profile.usernameHint'),
            error: m.errors['username'],
            shuffleLabel: m.t('profile.usernameShuffle'),
            onShuffle: m.suggest,
          )),
          OcInset(OcTextField(
            key: const Key('about'),
            controller: m.field('about'),
            label: m.t('profile.about'),
            hint: m.t('profile.aboutHint'),
            error: m.errors['about'],
            maxLength: 140,
            maxLines: 3,
          )),
        ],
      );

  @override
  EditProfileViewModel viewModelBuilder(BuildContext context) => EditProfileViewModel();
}
