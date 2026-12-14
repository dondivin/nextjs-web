import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_style.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'appearance_viewmodel.dart';

/// F5 Theme · F6 Bubbles · F7 Wallpaper · F8 Font.
class AppearanceView extends StackedView<AppearanceViewModel> {
  const AppearanceView({super.key, this.step = 1});

  final int step;

  @override
  Widget builder(BuildContext context, AppearanceViewModel m, Widget? child) {
    final p = context.oc;
    final look = m.look;
    String label(String prefix, Enum e) => m.t('app.$prefix.${e.name}');
    final steps = Row(children: [
      for (var i = 1; i <= 4; i++) ...[
        if (i > 1) const SizedBox(width: 5),
        Expanded(child: Container(height: 5, decoration: BoxDecoration(color: i <= step ? p.action : p.soft, borderRadius: OcShapes.r(3)))),
      ],
    ]);
    final preview = _ChatPreview(theirs: m.t('app.sampleTheirs'), mine: m.t('app.sampleMine'));

    final body = <Widget>[
      OcInset(Semantics(label: m.t('app.step', {'n': step}), child: steps)),
      switch (step) {
        1 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcInset(Text(m.t('app.themeIntro'), style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.inkSoft))),
            const SizedBox(height: OcSpace.m),
            OcInset(Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, alignment: WrapAlignment.center, children: [
              for (final x in m.palettes)
                OcPressable(
                  onTap: () => m.pickPalette(x),
                  selected: m.dayId == x.id,
                  label: x.label,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(borderRadius: OcShapes.r(OcShapes.softRadius + 3), border: Border.all(color: m.dayId == x.id ? p.action : Colors.transparent, width: 2)),
                    child: ExcludeSemantics(child: OcThemePreview(palette: x, style: m.theme.style, width: 160, height: 120, sample: m.t('app.sampleTheirs'), sampleMine: m.t('app.sampleMine'), action: m.t('groups.join'))),
                  ),
                ),
            ]), margin: OcSpace.m),
            OcSectionTitle(m.t('app.style')),
            OcInset(Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, children: [for (final s in OcStyle.values) OcChip(label: s.label, selected: s == m.theme.style, onTap: () => m.pickStyle(s))])),
            const SizedBox(height: OcSpace.m),
            OcInset(OcSurface(kind: OcSurfaceKind.card, radius: 22, child: OcSwitchRow(title: m.t('app.night'), value: m.night, onChanged: (_) => m.toggleNight())), margin: OcSpace.l),
          ]),
        2 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcInset(GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: OcSpace.s,
              crossAxisSpacing: OcSpace.s,
              childAspectRatio: 1.3,
              children: [
                for (final b in OcBubbleShape.values)
                  _Pick(
                    selected: look.bubble == b,
                    label: label('bubble', b),
                    onTap: () => m.setLook(look.copyWith(bubble: b)),
                    child: Theme(data: Theme.of(context).copyWith(extensions: [OcTheme.of(context).copyWith(look: look.copyWith(bubble: b))]), child: Builder(builder: (_) => preview)),
                  ),
              ],
            ), margin: OcSpace.l),
            OcSectionTitle(m.t('app.textSize')),
            OcInset(Row(children: [
              Text('A', style: OcType.body.copyWith(fontSize: 13, color: p.ink)),
              Expanded(
                child: Slider(
                  value: look.textScale,
                  min: OcChatLook.minScale,
                  max: OcChatLook.maxScale,
                  divisions: 9,
                  label: '${(look.textScale * 100).round()}%',
                  onChanged: (v) => m.setLook(look.copyWith(textScale: v)),
                ),
              ),
              Text('A', style: OcType.body.copyWith(fontSize: 22, color: p.ink)),
            ])),
          ]),
        3 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcInset(GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: OcSpace.s,
              crossAxisSpacing: OcSpace.s,
              childAspectRatio: .72,
              children: [
                for (final w in OcWallpaper.values)
                  _Pick(selected: look.wallpaper == w, label: label('wall', w), onTap: () => m.setLook(look.copyWith(wallpaper: w)), child: OcWallpaperSwatch(w)),
              ],
            ), margin: OcSpace.l),
            const SizedBox(height: OcSpace.m),
            OcInset(OcSurface(kind: OcSurfaceKind.card, radius: 22, child: OcSwitchRow(title: m.t('app.dimAtNight'), value: look.dimAtNight, onChanged: (v) => m.setLook(look.copyWith(dimAtNight: v)))), margin: OcSpace.l),
          ]),
        _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final f in OcChatFont.values)
              Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.l, 0, OcSpace.l, OcSpace.s),
                child: OcChoiceCard(title: label('font', f), hint: m.t('app.font.${f.name}Hint'), selected: look.font == f, onTap: () => m.setLook(look.copyWith(font: f))),
              ),
            const SizedBox(height: OcSpace.s),
            OcInset(ClipRRect(borderRadius: OcShapes.r(22), child: OcWallpaperView(child: Padding(padding: const EdgeInsets.all(OcSpace.l), child: preview))), margin: OcSpace.l),
          ]),
      },
    ];

    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.title,
      gap: OcSpace.m,
      actions: [OcButton(label: m.next, onTap: m.goNext, expand: true)],
      children: body,
    );
  }

  @override
  AppearanceViewModel viewModelBuilder(BuildContext context) => AppearanceViewModel(step: step);
}

/// a choice tile with an action-coloured edge when picked and its name under it
class _Pick extends StatelessWidget {
  const _Pick({required this.selected, required this.label, required this.onTap, required this.child});
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: label,
      child: OcPressable(
        onTap: onTap,
        scale: .97,
        child: Column(children: [
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(borderRadius: OcShapes.r(18), border: Border.all(color: selected ? p.action : p.line, width: selected ? 2 : 1)),
              child: ExcludeSemantics(child: ClipRRect(borderRadius: OcShapes.r(14), child: child)),
            ),
          ),
          const SizedBox(height: 4),
          ExcludeSemantics(child: Text(label, style: OcType.meta.copyWith(fontWeight: FontWeight.w600, color: selected ? p.action : p.ink))),
        ]),
      ),
    );
  }
}

/// two bubbles in the chosen look
class _ChatPreview extends StatelessWidget {
  const _ChatPreview({required this.theirs, required this.mine});
  final String theirs, mine;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 300,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            OcBubble(mine: false, text: theirs, time: '20:05'),
            const SizedBox(height: 6),
            OcBubble(mine: true, text: mine, time: '20:16'),
          ]),
        ),
      );
}
