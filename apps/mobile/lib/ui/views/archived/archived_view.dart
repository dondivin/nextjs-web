import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../models/chat_room.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../widgets/common/widgets.dart';
import 'archived_viewmodel.dart';

/// B6 Archived: the chats moved out of the list; a long-press moves one back.
class ArchivedView extends StackedView<ArchivedViewModel> {
  const ArchivedView({super.key});

  @override
  Widget builder(BuildContext context, ArchivedViewModel m, Widget? child) {
    final rows = m.rows;
    Widget tile(OcRoomRow row, {BuildContext? at, bool lifted = false}) {
      final pic = m.picture(row.room);
      return OcChatRow(
        avatar: OcAvatar(name: pic.name, gradient: pic.gradient, photo: pic.photo, online: pic.online, size: 52),
        title: row.room.title,
        lead: row.previewKind == OcPreviewKind.draft ? m.t('app.draft') : null,
        preview: row.preview,
        time: m.time(row),
        unread: row.unread,
        marked: row.marked,
        ticks: row.tick,
        muted: row.muted,
        semanticsLabel: row.room.title,
        onTap: lifted ? null : () => m.open(row.room),
        onLongPress: lifted ? null : () => m.actions(row, from: ocPlaceOf(at), preview: OcSurface(kind: OcSurfaceKind.sheet, radius: 24, child: tile(row, lifted: true))),
      );
    }

    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('app.archivedTitle'),
      gap: 0,
      children: [
        if (rows.isEmpty) OcEmptyState(icon: Icons.archive_outlined, title: m.t('app.archivedEmpty'), text: m.t('app.archivedHow')) else for (final r in rows) Builder(key: ValueKey(r.room.id), builder: (at) => tile(r, at: at)),
      ],
    );
  }

  @override
  ArchivedViewModel viewModelBuilder(BuildContext context) => ArchivedViewModel();
}
