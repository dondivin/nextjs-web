import 'dart:math';

import 'package:flutter/material.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../../services/picture_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import 'oc_pressable.dart';
import 'oc_wallpaper.dart';

/// One sticker to pick (the chat tray, the photo editor's strip).
class OcStickerTile extends StatelessWidget {
  const OcStickerTile({super.key, required this.url, required this.label, required this.onTap, this.onLongPress, this.size = 72, this.dark = false});

  final String url, label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double size;

  /// on the editor's black background
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      label: label,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .1),
        decoration: BoxDecoration(color: dark ? Colors.white10 : p.soft, borderRadius: OcShapes.r(16)),
        child: Image(image: OcKeptPicture(url), fit: BoxFit.contain, errorBuilder: (_, _, _) => Icon(Icons.image_not_supported_outlined, color: dark ? Colors.white38 : p.inkSoft)),
      ),
    );
  }
}

/// What the chat tray shows.
enum OcStickerTab { emoji, gif, recent, team, mine }

/// C8 The sticker tray under the message bar (in place of the keyboard, not a sheet): Emoji · GIF · Recent · Stickers · Mine
/// tabs, a grid of 4 ([emoji] and [gifs] bring their own). A tab is there when [labels] names it. [fileUrl] turns a stored address into one to load.
class OcStickerPanel extends StatelessWidget {
  const OcStickerPanel({
    super.key,
    required this.tab,
    required this.onTab,
    required this.recent,
    required this.team,
    required this.mine,
    required this.onPick,
    required this.fileUrl,
    required this.labels,
    required this.emptyLabel,
    this.emoji, this.gifs,
    this.height = 260,
    this.bare = false,
  });

  final OcStickerTab tab;
  final ValueChanged<OcStickerTab> onTab;
  final List<String> recent;
  final List<ApiTeamSticker> team;
  final List<ApiMySticker> mine;

  /// the sticker's stored address (what is sent)
  final ValueChanged<String> onPick;
  final String Function(String) fileUrl;

  /// what the Emoji and the GIF tab show
  final Widget? emoji, gifs;
  final double height;

  /// without the tabs (little room: the keyboard is up)
  final bool bare;

  /// the tabs there are, and their names
  final Map<OcStickerTab, String> labels;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final items = switch (tab) {
      OcStickerTab.emoji || OcStickerTab.gif => const <({String url, String label})>[],
      OcStickerTab.recent => [for (final u in recent) (url: u, label: labels[OcStickerTab.recent]!)],
      OcStickerTab.team => [for (final s in team) (url: s.url, label: s.name)],
      OcStickerTab.mine => [for (final s in mine) (url: s.url, label: labels[OcStickerTab.mine]!)],
    };
    // (it has its last size at once: OcTrayHost uncovers it)
    return SizedBox(
      key: const Key('chat-stickers'),
      height: height,
      child: OverflowBox(alignment: Alignment.topCenter, minHeight: max(height, bare ? 0 : 150), maxHeight: max(height, bare ? 0 : 150), child: Column(children: [
        if (!bare) SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
            children: [
              for (final t in OcStickerTab.values.where(labels.containsKey))
                Padding(
                  padding: const EdgeInsets.only(right: OcSpace.s, top: 6),
                  child: OcPressable(
                    onTap: () => onTab(t),
                    selected: t == tab,
                    label: labels[t],
                    child: AnimatedContainer(
                      duration: context.motion(OcMotion.colour),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: t == tab ? p.action : p.soft, borderRadius: OcShapes.r(16)),
                      child: Text(labels[t]!, style: OcType.label.copyWith(color: t == tab ? p.onAction : p.ink)),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(duration: context.motion(OcMotion.swap), child: KeyedSubtree(key: ValueKey(tab), child: tab == OcStickerTab.emoji
              ? emoji ?? const SizedBox.shrink()
              : tab == OcStickerTab.gif
              ? gifs ?? const SizedBox.shrink()
              : items.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(OcSpace.xl), child: Text(emptyLabel, textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.inkSoft))))
              : GridView.count(
                  crossAxisCount: 4,
                  padding: const EdgeInsets.all(OcSpace.m),
                  mainAxisSpacing: OcSpace.s,
                  crossAxisSpacing: OcSpace.s,
                  children: [for (final x in items) OcStickerTile(url: fileUrl(x.url), label: x.label, onTap: () => onPick(x.url))],
                ))),
        ),
      ])),
    );
  }
}

/// C8 A sticker sent on its own: the picture (140), no bubble, the time and ticks under it.
class OcStickerMessage extends StatelessWidget {
  const OcStickerMessage({super.key, required this.url, required this.mine, this.time, this.meta, this.reactions, this.onLongPress, this.semanticsLabel});

  final String url;
  final bool mine;
  final String? time;

  /// the ticks
  final Widget? meta;
  final Widget? reactions;
  final VoidCallback? onLongPress;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return Semantics(
      label: semanticsLabel,
      image: true,
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPress: onLongPress,
          child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            url.isEmpty ? const SizedBox.square(dimension: 140) : Image(image: OcKeptPicture(url, side: 512), width: 140, height: 140, fit: BoxFit.contain, errorBuilder: (_, _, _) => SizedBox.square(dimension: 140, child: Icon(Icons.image_not_supported_outlined, color: p.inkSoft))),
            OcOnWall.plate(context, Row(mainAxisSize: MainAxisSize.min, children: [
              if (time != null) Text(time!, style: OcType.tiny.copyWith(color: p.inkSoft)),
              if (meta != null) ...[const SizedBox(width: 3), meta!],
            ])),
            ?reactions,
          ]),
        ),
      ),
    );
  }
}
