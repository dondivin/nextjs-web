import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/data_service.dart';
import '../../../services/menu_service.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_message_menu.dart';

/// J11 Data and storage: the space the app's files take (Clear), and when chat photos load by themselves.
class DataStorageViewModel extends ReactiveViewModel with OcTexts {
  final data = locator<DataService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [data];

  int? bytes;

  Future<void> load() async {
    bytes = await data.cacheSize().catchError((Object _) => 0);
    rebuildUi();
  }

  /// "12.4 MB"
  String get size {
    final b = bytes;
    if (b == null) return '…';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
    if (b < 1024 * 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }

  Future<void> clear() async {
    await runBusyFuture(data.clearCache());
    await load();
  }

  String label(OcAutoLoad v) => t('app.data.${v.name}');

  Future<void> pickPhotos() async {
    final pick = await locator<MenuService>().show(
      title: t('app.data.photos'),
      closeLabel: t('md.close'),
      actions: [for (final v in OcAutoLoad.values) OcMenuAction(id: v.name, label: label(v), icon: v == data.photos ? Icons.check_rounded : null)],
    );
    final v = OcAutoLoad.values.where((x) => x.name == pick).firstOrNull;
    if (v != null) await data.setPhotos(v);
  }
}
