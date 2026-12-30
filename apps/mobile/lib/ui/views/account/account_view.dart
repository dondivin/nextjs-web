import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../constants/oc_features.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'account_viewmodel.dart';

/// F1 Account.
class AccountView extends StackedView<AccountViewModel> {
  const AccountView({super.key, this.embedded = false});

  /// shown as the Settings tab of the home screen: no back button, and room left for the bottom menu
  final bool embedded;

  @override
  Widget builder(BuildContext context, AccountViewModel m, Widget? child) {
    final p = context.oc;
    Widget group(String title, List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OcSectionTitle(title),
        OcInset(
          OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[if (i > 0) Divider(height: 1, indent: 56, color: p.line), rows[i]],
              ],
            ),
          ),
          margin: OcSpace.l,
        ),
      ],
    );
    Widget row(IconData icon, String title, VoidCallback onTap, {String? value}) => OcListRow(
      leading: Icon(icon, color: p.ink, size: 22),
      title: title,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: OcType.meta.copyWith(color: p.inkSoft),
              ),
            ),
          Icon(Icons.chevron_right_rounded, color: p.inkSoft),
        ],
      ),
      onTap: onTap,
    );
    return OcPage(
      back: embedded ? null : () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      gap: 0,
      children: [
        OcInset(
          Semantics(
            header: true,
            child: Text(m.t('app.dock.settings'), style: OcType.big.copyWith(color: p.ink)),
          ),
        ),
        const SizedBox(height: OcSpace.m),
        OcInset(
          OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: OcListRow(
              leading: OcAvatar(name: m.name, gradient: m.gradient, photo: m.photo, size: 56, story: false),
              title: m.name,
              subtitle: m.email,
              trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
              onTap: m.editProfile,
            ),
          ),
          margin: OcSpace.l,
        ),
        group(m.t('app.lookAndFeel'), [
          row(Icons.palette_outlined, m.t('app.theme'), m.theme, value: m.themeName),
          row(Icons.text_fields_rounded, m.t('app.bubblesFont'), m.bubbles),
          row(Icons.wallpaper_rounded, m.t('app.themeWall'), m.wallpaper),
          row(Icons.language_rounded, m.t('app.language'), m.languages, value: m.language),
        ]),
        group(m.t('app.privacy'), [
          row(Icons.lock_outline_rounded, m.t('app.whoCanMessage'), m.whoCanMessage, value: m.policy),
          row(Icons.visibility_outlined, m.t('app.lastSeen'), m.lastSeen),
          row(Icons.donut_large_rounded, m.t('stories.privacy'), m.storyPrivacy),
          row(Icons.inbox_outlined, m.t('people.requests'), m.requestsScreen, value: m.requests > 0 ? '${m.requests}' : null),
          row(Icons.person_off_outlined, m.t('app.blockedTitle'), m.blockedScreen, value: m.blocked > 0 ? '${m.blocked}' : null),
          if (OcFeatures.appLock) row(Icons.fingerprint_rounded, m.t('app.lock.title'), m.appLock, value: m.lockValue),
          row(Icons.verified_user_outlined, m.t('app.security.title'), m.securityScreen),
        ]),
        group(m.t('app.more'), [
          if (OcFeatures.matches) ...[
            row(Icons.shield_outlined, m.t('app.myTeams'), m.teamsScreen, value: m.teamsValue),
            row(Icons.bar_chart_rounded, m.t('app.myPredictions'), m.predictionsScreen),
          ],
          row(Icons.bookmark_border_rounded, m.t('app.savedTitle'), m.savedScreen, value: m.savedCount > 0 ? '${m.savedCount}' : null),
          row(Icons.cloud_upload_outlined, m.t('app.backup.title'), m.backupScreen, value: m.backupValue),
          row(Icons.notifications_none_rounded, m.t('app.notifications'), m.notifications),
          row(Icons.data_usage_rounded, m.t('app.data.title'), m.dataScreen),
          row(Icons.dark_mode_outlined, m.t('app.takeBreak'), m.takeBreak, value: m.breakValue),
          row(Icons.gavel_rounded, m.termsTitle, m.terms),
          row(Icons.privacy_tip_outlined, m.t('app.privacyPolicy'), m.privacyPolicy),
          row(Icons.help_outline_rounded, m.t('app.help'), m.help),
          if (m.devTools) row(Icons.palette_outlined, m.t('app.devGallery'), m.gallery),
        ]),
        const SizedBox(height: OcSpace.l),
        Center(
          child: OcButton(label: m.t('auth.signOut'), kind: OcButtonKind.plain, busy: m.isBusy, onTap: m.signOut),
        ),
        Center(
          child: OcButton(key: const Key('account-delete'), label: m.t('app.deleteAccount'), kind: OcButtonKind.plain, onTap: m.deleteAccount),
        ),
        // (the licence of the animated reactions asks for this credit)
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.s, OcSpace.l, 0),
          child: Text(m.t('app.credits.emoji'), textAlign: TextAlign.center, style: OcType.tiny.copyWith(color: context.oc.inkSoft)),
        ),
        SizedBox(height: embedded ? OcDock.space : OcSpace.xl),
      ],
    );
  }

  @override
  AccountViewModel viewModelBuilder(BuildContext context) => AccountViewModel();
}
