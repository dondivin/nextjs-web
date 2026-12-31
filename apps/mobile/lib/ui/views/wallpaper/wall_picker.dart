import 'dart:math';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/api_service.dart';
import '../../../services/config_service.dart';
import '../../../services/logger_service.dart';
import '../../../services/theme_service.dart';
import '../../../services/page_note_service.dart';
import '../../../services/wallpaper_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_chat_look.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

class WallPickerModel extends ReactiveViewModel with OcTexts {
  WallPickerModel(this.room);

  /// null: for all chats
  final String? room;
  final _walls = locator<WallpaperService>();
  final _theme = locator<ThemeService>();
  final _config = locator<ConfigService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_walls, _theme, _config];

  /// the look here, and what is drawn behind the messages
  OcChatLook get look => _walls.look(room);
  OcWall get wall => look.paper;

  Future<void> pickTheme(OcChatTheme t) => _walls.setTheme(t.id, room: room);
  bool isTheme(OcChatTheme t) => !same && look.theme == t.id;

  /// the strip of themes starts where the picked one is
  late final ScrollController strip = ScrollController(
    initialScrollOffset: max(0, (OcChatTheme.all.indexWhere((t) => t.id == look.theme) - 1) * (WallPicker.tile + OcSpace.s)),
  );

  @override
  void dispose() {
    strip.dispose();
    super.dispose();
  }
  bool get same => room != null && !_walls.hasOwn(room!);

  /// this one is chosen here (a chat that is like the others has none of its own)
  bool isOn(OcWall w) => !same && (w.isOwn ? look.wall.isOwn || look.wall == OcWall.pattern(look.chat.wallpaper) : look.wall.darker(0) == w);
  bool isTeam(ApiWallpaper w) => !same && wall.team == w.id;

  /// my own photo, when that is what is there
  bool get mine => !same && wall.file != null && wall.team == null;

  ImageProvider? get picture => _walls.picture(wall);
  ImageProvider? get small => _walls.picture(wall, width: 360);
  List<ApiWallpaper> get team => _config.config?.wallpapers ?? const [];
  String url(ApiWallpaper w) => locator<ApiService>().fileUrl(w.url);
  bool get dimAtNight => _theme.look.dimAtNight;
  Future<void> setDimAtNight(bool v) => _theme.setLook(_theme.look.copyWith(dimAtNight: v));

  Future<void> pick(OcWall w) => _walls.set(w, room: room);
  Future<void> likeOthers() => _walls.unset(room!);

  /// the slider: seen as it moves, kept when it is let go
  void darken(double v, {bool keep = false}) => _walls.set(wall.darker(v), room: room, keep: keep);

  /// what is being fetched: '' my photo, a team's id
  String? busyWith;

  Future<void> choosePhoto() => _take('', _walls.pickPhoto);
  Future<void> takeTeam(ApiWallpaper w) => _take(w.id, () => _walls.take(w));

  Future<void> _take(String what, Future<OcWall?> Function() get) async {
    if (busyWith != null) return;
    busyWith = what;
    rebuildUi();
    try {
      final w = await get();
      if (w != null) await pick(w);
    } catch (e) {
      locator<LoggerService>().warn('wallpaper: not taken', e);
      locator<PageNoteService>().say(t('app.wall.failed'));
    } finally {
      busyWith = null;
      if (!disposed) rebuildUi();
    }
  }
}

/// F7 The choice of a chat theme and of a wallpaper, with the chat as it will look: the themes, my photo and the team's
/// pictures, patterns, colours. It applies at once. On its own page (WallpaperView) and as a step of Appearance.
class WallPicker extends StackedView<WallPickerModel> {
  const WallPicker({super.key, this.room});

  final String? room;

  /// how wide one theme is in the strip
  static const tile = 112.0;

  @override
  Widget builder(BuildContext context, WallPickerModel m, Widget? child) {
    final p = context.oc;
    final chat = OcChatPreview(theirs: m.t('app.sampleTheirs'), mine: m.t('app.sampleMine'), them: m.t('app.sampleName'), me: m.t('chat.you'));
    final small = OcChatPreview(small: true, theirs: m.t('app.sampleHi'), mine: m.t('app.sampleOk'), them: m.t('app.sampleName'), me: m.t('chat.you'));
    Widget grid(List<Widget> tiles) => OcInset(GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: OcSpace.s,
          crossAxisSpacing: OcSpace.s,
          childAspectRatio: .72,
          children: tiles,
        ));
    Widget busy(bool on, Widget w) => Stack(fit: StackFit.expand, children: [
          w,
          if (on) const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OcInset(Text(m.t(room == null ? 'app.wall.forAll' : 'app.wall.forChat'), style: OcType.body.copyWith(color: p.inkSoft))),
      const SizedBox(height: OcSpace.m),
      OcInset(
        ClipRRect(
          borderRadius: OcShapes.r(22),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(borderRadius: OcShapes.r(22), border: Border.all(color: p.line)),
            child: SizedBox(
              key: const Key('wall-preview'),
              height: 230,
              child: OcChatSkin(
                look: m.look,
                child: _Page(child: OcWallpaperView(picture: m.picture, child: Padding(padding: const EdgeInsets.all(OcSpace.l), child: Center(child: chat)))),
              ),
            ),
          ),
        ),
      ),
      OcSwap(
        child: m.wall.file == null || m.same
            ? null
            : Padding(
                key: const Key('wall-darken'),
                padding: const EdgeInsets.fromLTRB(OcSpace.screen, OcSpace.s, OcSpace.screen, 0),
                child: Row(children: [
                  Text(m.t('app.wall.darken'), style: OcType.body.copyWith(color: p.ink)),
                  Expanded(
                    child: Slider(
                      value: m.wall.dim,
                      max: OcWall.maxDim,
                      divisions: 16,
                      label: '${(m.wall.dim * 100).round()}%',
                      onChanged: m.darken,
                      onChangeEnd: (v) => m.darken(v, keep: true),
                    ),
                  ),
                ]),
              ),
      ),
      if (room != null) ...[
        const SizedBox(height: OcSpace.m),
        OcInset(
          OcSurface(
            kind: OcSurfaceKind.card,
            radius: 22,
            child: Semantics(
              inMutuallyExclusiveGroup: true,
              checked: m.same,
              child: OcListRow(key: const Key('wall-same'), title: m.t('app.wall.same'), trailing: OcMark(m.same), onTap: m.likeOthers),
            ),
          ),
        ),
      ],
      OcSectionTitle(m.t('app.chatTheme')),
      // (tall enough for the name at the phone's text size)
      SizedBox(
        height: 148 + OcType.lineOf(context, OcType.meta),
        child: ListView.separated(
          key: const Key('chat-themes'),
          controller: m.strip,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
          itemCount: OcChatTheme.all.length,
          separatorBuilder: (_, _) => const SizedBox(width: OcSpace.s),
          itemBuilder: (context, i) {
            final theme = OcChatTheme.all[i];
            return SizedBox(
              width: tile,
              child: OcPickTile(
                key: Key('chat-theme-${theme.id}'),
                selected: m.isTheme(theme),
                label: m.t('app.chatTheme.${theme.id}'),
                onTap: () => m.pickTheme(theme),
                child: OcChatSkin(
                  look: OcChatLook(theme: theme.id),
                  child: _Page(child: OcWallpaperView(child: Center(child: Padding(padding: const EdgeInsets.all(OcSpace.xs), child: small)))),
                ),
              ),
            );
          },
        ),
      ),
      OcSectionTitle(m.t('app.wall.photos')),
      grid([
        OcPickTile(
          key: const Key('wall-photo'),
          selected: m.mine,
          label: m.t(m.mine ? 'app.wall.mine' : 'app.wall.choose'),
          onTap: m.choosePhoto,
          child: busy(
            m.busyWith == '',
            m.mine
                ? OcWallpaperSwatch(m.wall, picture: m.small)
                : ColoredBox(color: p.soft, child: m.busyWith == '' ? null : Icon(Icons.add_photo_alternate_outlined, size: 30, color: p.action)),
          ),
        ),
        for (final w in m.team)
          OcPickTile(
            key: Key('wall-team-${w.id}'),
            selected: m.isTeam(w),
            label: w.name,
            onTap: () => m.takeTeam(w),
            child: busy(
              m.busyWith == w.id,
              ColoredBox(
                color: p.soft,
                child: Image.network(m.url(w), fit: BoxFit.cover, cacheWidth: 360, errorBuilder: (_, _, _) => Icon(Icons.image_not_supported_outlined, color: p.inkSoft)),
              ),
            ),
          ),
      ]),
      OcSectionTitle(m.t('app.wall.patterns')),
      grid([
        // (the one that comes with the theme; the same one isn't offered twice)
        OcPickTile(
          key: const Key('wall-own'),
          selected: m.isOn(OcWall.own),
          label: m.t('app.own'),
          onTap: () => m.pick(OcWall.own),
          child: OcChatSkin(look: m.look, child: _Page(child: OcWallpaperSwatch(OcWall.pattern(m.look.chat.wallpaper)))),
        ),
        for (final w in OcWallpaper.values)
          if (w != m.look.chat.wallpaper) OcPickTile(
            key: Key('wall-${w.name}'),
            selected: m.isOn(OcWall.pattern(w)),
            label: m.t('app.wall.${w.name}'),
            onTap: () => m.pick(OcWall.pattern(w)),
            child: OcChatSkin(look: m.look, child: _Page(child: OcWallpaperSwatch(OcWall.pattern(w)))),
          ),
      ]),
      OcSectionTitle(m.t('app.wall.colours')),
      OcInset(
        GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: OcSpace.s,
          crossAxisSpacing: OcSpace.s,
          children: [
            for (final (i, c) in OcWall.colours.indexed)
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: m.isOn(OcWall.colour(c)),
                label: m.t('app.wall.colour', {'n': i + 1}),
                child: OcPressable(
                  key: Key('wall-colour-$i'),
                  onTap: () => m.pick(OcWall.colour(c)),
                  child: AnimatedContainer(
                    duration: context.motion(OcMotion.colour),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: m.isOn(OcWall.colour(c)) ? p.action : p.line, width: 2)),
                    child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: Color(c))),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (room == null) ...[
        const SizedBox(height: OcSpace.l),
        OcInset(OcSurface(kind: OcSurfaceKind.card, radius: 22, child: OcSwitchRow(title: m.t('app.dimAtNight'), value: m.dimAtNight, onChanged: m.setDimAtNight))),
      ],
    ]);
  }

  @override
  WallPickerModel viewModelBuilder(BuildContext context) => WallPickerModel(room);
}

/// the page of a chat, under its wallpaper
class _Page extends StatelessWidget {
  const _Page({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => OcBackground(still: true, child: child);
}
