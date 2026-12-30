import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_style.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import '../wallpaper/wall_picker.dart';
import 'appearance_viewmodel.dart';

/// F5 Theme of the app · F7 Chat theme and wallpaper · F6 Bubbles · F8 Font.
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
    final preview = OcChatPreview(theirs: m.t('app.sampleTheirs'), mine: m.t('app.sampleMine'), them: m.t('app.sampleName'), me: m.t('chat.you'));

    final body = <Widget>[
      OcInset(Semantics(label: m.t('app.step', {'n': step}), child: steps)),
      switch (step) {
        1 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcInset(Text(m.t('app.themeIntro'), style: OcType.body.copyWith(color: p.inkSoft))),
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
        2 => const WallPicker(),
        3 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcInset(GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: OcSpace.s,
              crossAxisSpacing: OcSpace.s,
              childAspectRatio: 1.3,
              children: [
                // (null: the ones that come with the chat theme; the same ones aren't offered twice)
                for (final b in [null, ...OcBubbleShape.values.where((b) => b != look.chat.bubble)])
                  OcPickTile(
                    key: Key('bubble-${b?.name ?? 'own'}'),
                    selected: b == null ? look.shape == look.chat.bubble : look.bubble == b,
                    label: b == null ? m.t('app.own') : label('bubble', b),
                    onTap: () => m.setLook(look.copyWith(bubble: () => b)),
                    child: OcChatSkin(
                      look: look.copyWith(bubble: () => b),
                      child: Builder(builder: (context) => ColoredBox(color: look.chat.palette == null ? Colors.transparent : context.oc.ground, child: Center(child: preview))),
                    ),
                  ),
              ],
            ), margin: OcSpace.l),
            OcSectionTitle(m.t('app.textSize')),
            OcInset(Row(children: [
              Text('A', style: OcType.tiny.copyWith(color: p.ink)),
              Expanded(
                child: Slider(
                  value: look.textScale,
                  min: OcChatLook.minScale,
                  max: OcChatLook.maxScale,
                  divisions: 15,
                  label: '${(look.textScale * 100).round()}%',
                  onChanged: (v) => m.setLook(look.copyWith(textScale: v)),
                ),
              ),
              Text('A', style: OcType.title.copyWith(fontWeight: FontWeight.w500, color: p.ink)),
            ])),
          ]),
        _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OcInset(
              ClipRRect(
                borderRadius: OcShapes.r(22),
                child: OcChatSkin(
                  look: look,
                  child: Builder(builder: (context) => ColoredBox(color: context.oc.ground, child: OcWallpaperView(picture: m.wallPicture, child: Padding(padding: const EdgeInsets.all(OcSpace.l), child: preview)))),
                ),
              ),
              margin: OcSpace.l,
            ),
            const SizedBox(height: OcSpace.m),
            OcInset(GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: OcSpace.s,
              crossAxisSpacing: OcSpace.s,
              childAspectRatio: 1.25,
              children: [
                for (final f in OcChatFont.values)
                  OcPickTile(
                    key: Key('font-${f.name}'),
                    selected: look.font == f,
                    label: m.fontName(f),
                    onTap: () => m.setLook(look.copyWith(font: f)),
                    // (written in the font itself)
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
                      // (a picture of the font: smaller when big text or a long hint doesn't fit)
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text('Aa', style: f.on(OcType.big.copyWith(color: p.ink))),
                              const SizedBox(height: 2),
                              Text(m.fontHint(f), textAlign: TextAlign.center, style: f.on(OcType.meta.copyWith(color: p.inkSoft))),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ), margin: OcSpace.l),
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
