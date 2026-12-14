import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../utils/format.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'catch_up_viewmodel.dart';

/// J2 While you were away: a card per match with goals since I left (Jump to the goal · Read all), then "Also new".
class CatchUpView extends StackedView<CatchUpViewModel> {
  const CatchUpView({super.key});

  @override
  Widget builder(BuildContext context, CatchUpViewModel m, Widget? child) {
    final p = context.oc;
    return PopScope(
      onPopInvokedWithResult: (_, _) => m.done(),
      child: OcPage(
        back: () => Navigator.of(context).maybePop(),
        backLabel: m.t('app.back'),
        title: m.t('app.catchUpTitle'),
        gap: OcSpace.m,
        children: [
          if (m.sinceLabel.isNotEmpty) OcInset(Text(m.sinceLabel, style: OcType.meta.copyWith(color: p.inkSoft))),
          for (final x in m.matches)
            OcInset(OcSurface(
              kind: OcSurfaceKind.card,
              radius: OcShapes.cardRadius,
              padding: const EdgeInsets.all(OcSpace.l),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  OcTag(m.matchStatus(x.room)),
                  const SizedBox(width: OcSpace.s),
                  Expanded(child: Text(m.score(x.room), maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(fontWeight: FontWeight.w700, color: p.ink))),
                ]),
                const SizedBox(height: OcSpace.s),
                Text(m.matchLine(x), style: OcType.body.copyWith(fontWeight: FontWeight.w400, color: p.inkSoft)),
                const SizedBox(height: OcSpace.m),
                Wrap(spacing: OcSpace.s, runSpacing: OcSpace.s, children: [
                  OcButton(label: m.t('app.jumpTo', {'min': OcFormat.minute(m.firstGoal(x))}), onTap: () => m.jump(x.room, m.firstGoal(x))),
                  OcButton(label: m.t('app.readAll'), kind: OcButtonKind.soft, onTap: () => m.readAll(x.room)),
                ]),
              ]),
            )),
          if (m.chats.isNotEmpty) ...[
            OcSectionTitle(m.t('app.alsoNew')),
            OcInset(OcSurface(
              kind: OcSurfaceKind.card,
              radius: OcShapes.cardRadius,
              child: Column(children: [
                for (final r in m.chats)
                  OcListRow(
                    leading: () {
                      final pic = m.chat.roomPicture(r.room);
                      return OcAvatar(name: pic.name, gradient: pic.gradient, photo: pic.photo, size: 44);
                    }(),
                    title: r.room.title,
                    subtitle: '${m.t('app.messagesN', {'n': r.unread})} · ${r.preview}',
                    trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                    onTap: () => m.open(r.room),
                  ),
              ]),
            )),
          ],
        ],
      ),
    );
  }

  @override
  CatchUpViewModel viewModelBuilder(BuildContext context) => CatchUpViewModel();
}
