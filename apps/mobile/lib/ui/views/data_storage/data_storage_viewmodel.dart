import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/space.dart';
import '../../../services/data_service.dart';
import '../../../services/menu_service.dart';
import '../../../services/space_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../common/oc_space_labels.dart';
import '../../widgets/common/oc_message_menu.dart';

/// J11 Data and storage: the space the app takes and what makes it up, the chats by size (a tap: free space there),
/// temporary files (Clear), and which files of chats download by themselves.
class DataStorageViewModel extends ReactiveViewModel with OcTexts, OcSpaceLabels {
  final data = locator<DataService>();
  final _space = locator<SpaceService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [data, chat];

  /// null: still being measured
  OcPhoneSpace? space;

  Future<void> load() async {
    try {
      space = await _space.measure();
    } catch (_) {
      space ??= const OcPhoneSpace(rooms: [], temp: 0, other: 0);
    }
    if (!disposed) rebuildUi();
  }

  /// "12.4 MB"
  String get size => space == null ? '…' : OcFormat.size(space!.bytes);
  String get tempSize => space == null ? '…' : OcFormat.size(space!.temp);

  List<(String, int)> get parts {
    final s = space;
    return [
      if (s != null) ...[
        for (final k in OcFileKind.values) (kindLabel(k), s.of(k)),
        (t('app.data.messages'), s.text),
        // (temporary files, stories, files waiting to be sent)
        (t('app.data.other'), s.temp + s.other + s.rooms.fold(0, (n, r) => n + r.waiting)),
      ],
    ];
  }

  // ---- the chats ----
  static const few = 10;
  bool _all = false;
  int get chats => space?.rooms.length ?? 0;
  bool get canShowAll => !_all && chats > few;
  void showAll() {
    _all = true;
    rebuildUi();
  }

  List<OcRoomSpace> get rooms => _all ? space?.rooms ?? const [] : [...?space?.rooms.take(few)];

  /// "Videos 3 · Photos 12", what takes the most first
  String detail(OcRoomSpace r) {
    final kinds = r.files.entries.toList()..sort((a, b) => b.value.bytes.compareTo(a.value.bytes));
    final list = [for (final e in kinds) '${kindLabel(e.key)} ${e.value.count}'];
    return list.isEmpty ? t('app.data.textOnly') : list.join(' · ');
  }

  Future<void> open(OcRoomSpace r) async {
    await locator<NavigationService>().navigateToRoomSpaceView(room: r.room);
    await load();
  }

  Future<void> clear() async {
    await runBusyFuture(_space.clear());
    await load();
  }

  // ---- what downloads by itself ----
  String label(OcAutoLoad v) => t('app.data.${v.name}');

  /// voice messages always come: nothing to choose
  static const kinds = [OcFileKind.photo, OcFileKind.video, OcFileKind.doc];

  Future<void> pick(OcFileKind k) async {
    final pick = await locator<MenuService>().show(
      title: kindLabel(k),
      closeLabel: t('md.close'),
      actions: [for (final v in OcAutoLoad.values) OcMenuAction(id: v.name, label: label(v), icon: v == data.autoOf(k) ? Icons.check_rounded : null)],
    );
    final v = OcAutoLoad.values.where((x) => x.name == pick).firstOrNull;
    if (v != null) await data.setAuto(k, v);
  }
}
