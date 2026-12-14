import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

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
          Center(child: ListenableBuilder(listenable: m.field('name'), builder: (_, _) => OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 96))),
          Center(
            child: Wrap(spacing: OcSpace.s, alignment: WrapAlignment.center, children: [
              OcButton(label: m.t('auth.avatar.shuffle'), icon: Icons.shuffle_rounded, kind: OcButtonKind.soft, onTap: m.shuffle),
              if (m.photo != null) OcButton(label: m.t('app.removePhoto'), kind: OcButtonKind.plain, onTap: m.dropPhoto),
            ]),
          ),
          OcInset(Text(m.t('auth.profileIntro'), textAlign: TextAlign.center)),
          if (m.notice != null) OcInset(OcNotice(text: m.notice!)),
          OcInset(OcTextField(controller: m.field('name'), label: m.t('auth.username'), error: m.errors['name'], maxLength: 24)),
        ],
      );

  @override
  EditProfileViewModel viewModelBuilder(BuildContext context) => EditProfileViewModel();
}
