import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'welcome_viewmodel.dart';

/// A3 Welcome.
class WelcomeView extends StackedView<WelcomeViewModel> {
  const WelcomeView({super.key});

  @override
  Widget builder(BuildContext context, WelcomeViewModel m, Widget? child) {
    final p = context.oc;
    return OcPage(
      header: false,
      top: 0,
      gap: 0,
      actions: [OcButton(label: m.t('app.getStarted'), onTap: m.start, expand: true)],
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.m, OcSpace.l, 0),
          child: Row(children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: OcLogo(size: 30, bubble: p.action, marks: p.onAction, word: m.siteName, wordColor: p.ink, wordSize: 24, label: m.siteName))),
            const SizedBox(width: OcSpace.s),
            if (m.manyLanguages)
              OcPressable(
                onTap: m.isBusy ? null : m.pickLanguage,
                label: '${m.t('app.language')}: ${m.language}',
                child: OcSurface(
                  kind: OcSurfaceKind.card,
                  radius: 19,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.language_rounded, size: 17, color: p.ink),
                    const SizedBox(width: 6),
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 120), child: Text(m.language, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.small.copyWith(color: p.ink))),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: OcSpace.xl),
        OcInset(OcChatHero(question: m.t('app.hero.question'), reply: m.t('app.hero.reply'), last: m.t('app.hero.last'), joined: m.t('app.hero.joined'), secure: m.t('app.hero.secure'))),
        const SizedBox(height: OcSpace.xl),
        // (each line of the title arrives after the one above; a `__em__` stays inside its line)
        for (final (i, line) in m.raw('app.welcomeTitle').split('\n').indexed)
          OcInset(OcArrive.onFade(index: i, child: OcRichText(line, style: OcScreenTitle.heroStyle(p.ink), emColor: p.action))),
        const SizedBox(height: OcSpace.m),
        OcInset(OcArrive.onFade(index: m.raw('app.welcomeTitle').split('\n').length, child: Text(m.t('app.welcomeIntro'), style: OcScreenTitle.heroIntro(p.inkSoft)))),
      ],
    );
  }

  @override
  WelcomeViewModel viewModelBuilder(BuildContext context) => WelcomeViewModel();
}
