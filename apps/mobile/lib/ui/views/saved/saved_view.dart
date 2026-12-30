import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../common/oc_media_source.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'saved_viewmodel.dart';

/// I5 Saved messages: filter chips, a card per message (who, where, the text, the bookmark), photos as tiles.
class SavedView extends StackedView<SavedViewModel> {
  const SavedView({super.key});

  @override
  Widget builder(BuildContext context, SavedViewModel m, Widget? child) {
    final p = context.oc;
    final items = m.items;
    Widget card(OcSaved x) {
      final who = m.who(x), photo = m.photo(x);
      return OcPressable(
        onTap: m.canOpen(x) ? () => m.open(x) : null,
        scale: .99,
        label: '${x.author}, ${m.where(x)}',
        child: OcSurface(
          kind: OcSurfaceKind.card,
          radius: OcShapes.cardRadius,
          padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.m, OcSpace.xs, OcSpace.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              OcAvatar(name: x.message.by == null ? who.name : m.chat.avatarName(x.message.by!), gradient: who.gradient, photo: who.photo, size: 24),
              const SizedBox(width: OcSpace.s),
              Flexible(child: Text(x.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(fontWeight: FontWeight.w700, color: p.ink))),
              const SizedBox(width: 6),
              Expanded(child: Text(m.where(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.tiny.copyWith(color: p.inkSoft))),
              OcIconButton(icon: Icons.bookmark_rounded, label: m.t('app.unsave'), onTap: () => m.remove(x)),
            ]),
            if (photo != null)
              Padding(
                padding: const EdgeInsets.only(top: OcSpace.xs, right: OcSpace.m),
                child: ClipRRect(
                  borderRadius: OcShapes.r(OcShapes.softRadius),
                  child: AspectRatio(aspectRatio: 16 / 9, child: Image(image: OcMediaSource.image(photo), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: p.soft))),
                ),
              ),
            if ((x.message.text.isNotEmpty && x.message.gif == null) || photo == null)
              Padding(
                padding: const EdgeInsets.only(top: OcSpace.xs, right: OcSpace.m),
                child: Text(m.text(x), style: OcType.body.copyWith(color: p.ink)),
              ),
          ]),
        ),
      );
    }

    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.savedTitle'),
      gap: OcSpace.s,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
          child: Row(children: [
            for (final f in SavedFilter.values) ...[
              OcChip(label: m.label(f), selected: m.filter == f, onTap: () => m.pick(f)),
              const SizedBox(width: OcSpace.s),
            ],
          ]),
        ),
        if (items.isEmpty)
          OcEmptyState(icon: Icons.bookmark_border_rounded, title: m.t('app.savedEmpty'), text: m.t('app.savedEmptyHint'))
        else
          for (final x in items) OcInset(KeyedSubtree(key: ValueKey(x.message.id), child: card(x))),
      ],
    );
  }

  @override
  SavedViewModel viewModelBuilder(BuildContext context) => SavedViewModel();
}
