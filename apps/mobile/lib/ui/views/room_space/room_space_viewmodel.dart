import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.dialogs.dart';
import '../../../app/app.locator.dart';
import '../../../models/space.dart';
import '../../../services/space_service.dart';
import '../../../utils/format.dart';
import '../../common/oc_form_model.dart';
import '../../common/oc_space_labels.dart';

/// J11 What one chat takes on this phone, by kind of file; the picked kinds leave the phone, the messages stay.
class RoomSpaceViewModel extends ReactiveViewModel with OcTexts, OcSpaceLabels {
  RoomSpaceViewModel({required this.room});

  /// the server's room id
  final String room;
  final _space = locator<SpaceService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// null: still being measured
  OcRoomSpace? space;
  final picked = {...OcFileKind.values};

  Future<void> load() async {
    try {
      space = (await _space.measure()).rooms.where((r) => r.room == room).firstOrNull ?? OcRoomSpace(room: room);
    } catch (_) {
      space ??= OcRoomSpace(room: room);
    }
    if (!disposed) rebuildUi();
  }

  String get title => pictureOf(room).name;
  String get size => space == null ? '…' : OcFormat.size(space!.bytes);

  List<(OcFileKind, OcSpacePart)> get files => [for (final k in OcFileKind.values) if (space?.files[k] case final x?) (k, x)];

  void toggle(OcFileKind k) {
    if (!picked.remove(k)) picked.add(k);
    rebuildUi();
  }

  /// what the button would free
  int get free => files.fold(0, (n, x) => n + (picked.contains(x.$1) ? x.$2.free : 0));

  /// files that can't go (saved messages, or the server no longer has them)
  int get stays => files.fold(0, (n, x) => n + x.$2.bytes - x.$2.free);

  Future<void> freeUp() async {
    if (isBusy || free == 0) return;
    final sure = await locator<DialogService>().showCustomDialog(
      variant: DialogType.confirm,
      title: t('app.data.freeConfirm', {'size': OcFormat.size(free)}),
      description: t(isIn(room) ? 'app.data.freeText' : 'app.data.freeTextLeft'),
      mainButtonTitle: t('app.data.freeGo'),
      secondaryButtonTitle: t('search.cancel'),
      data: true,
    );
    if (sure?.confirmed != true) return;
    await runBusyFuture(_space.free(room, {...picked}));
    await load();
  }
}
