import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/place.dart';
import '../../../services/chat_service.dart';
import '../../../services/config_service.dart';
import '../../../services/place_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// Send location: where the phone is now, with the street's name (it can be changed). The page gives back the place; nothing is
/// sent before Send.
class PlaceSendViewModel extends ReactiveViewModel with OcTexts {
  PlaceSendViewModel({required this.room});

  final String room;
  final chat = locator<ChatService>();
  final _places = locator<PlaceService>();
  final name = TextEditingController();

  /// null and no [problem]: still looking
  OcPlace? place;
  OcPlaceProblem? problem;

  /// why it can't be sent (shown after Send)
  String? refusal;
  bool _typed = false, _closed = false;

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  bool get inGroup => OcRoomIds.pmUid(room) == null;

  Future<void> find() async {
    place = problem = null;
    rebuildUi();
    final r = await _places.here();
    if (_closed) return;
    place = r.place;
    problem = r.problem;
    rebuildUi();
    if (place == null) return;
    final street = await _places.street(place!, locator<ConfigService>().locale);
    if (_closed || _typed || street == null) return;
    name.text = String.fromCharCodes(street.runes.take(OcPlace.nameMax));
    rebuildUi();
  }

  void typed(String _) {
    _typed = true;
    refusal = null;
    rebuildUi();
  }

  void send() {
    final p = place, n = name.text.trim();
    if (p == null) return;
    refusal = n.isEmpty ? null : n.length > OcPlace.nameMax ? t('chat.err.tooLong', {'n': OcPlace.nameMax}) : chat.problem(room, n);
    if (refusal != null) return rebuildUi();
    locator<NavigationService>().back(result: p.named(n));
  }

  @override
  void dispose() {
    _closed = true;
    name.dispose();
    super.dispose();
  }
}

class PlaceSendView extends StackedView<PlaceSendViewModel> {
  const PlaceSendView({super.key, required this.room});

  final String room;

  @override
  void onViewModelReady(PlaceSendViewModel viewModel) => viewModel.find();

  @override
  Widget builder(BuildContext context, PlaceSendViewModel m, Widget? child) {
    final p = context.oc, place = m.place;
    Widget line(String s) => OcInset(Text(s, style: OcType.meta.copyWith(color: p.inkSoft)));
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('place.title'),
      gap: OcSpace.m,
      actions: [
        if (m.refusal case final why?) Text(why, key: const Key('place-error'), textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.bad)),
        if (m.problem != null)
          OcButton(key: const Key('place-retry'), label: m.t('place.retry'), icon: Icons.refresh_rounded, expand: true, onTap: m.find)
        else
          OcButton(key: const Key('place-send'), label: m.t('place.send'), icon: Icons.send_rounded, expand: true, onTap: place == null ? null : m.send),
      ],
      children: [
        if (place == null) ...[
          const SizedBox(height: OcSpace.xl),
          Center(
            child: OcPulse(
              live: m.problem == null,
              child: OcChange.pop(
                value: m.problem == null,
                child: Icon(m.problem == null ? Icons.location_searching_rounded : Icons.location_off_outlined, size: 48, color: m.problem == null ? p.action : p.inkSoft),
              ),
            ),
          ),
          OcInset(Text(
            m.t(switch (m.problem) { null => 'place.finding', OcPlaceProblem.off => 'place.off', OcPlaceProblem.notFound => 'place.notFound' }),
            key: const Key('place-state'),
            textAlign: TextAlign.center,
            style: OcType.body.copyWith(color: p.ink),
          )),
        ] else ...[
          OcInset(OcPlaceCard(title: m.t('place.label'), lines: [place.coordinates, if (place.acc case final a?) m.t('place.accuracy', {'n': OcPlace.metres(a)})])),
          OcInset(OcTextField(key: const Key('place-name'), controller: m.name, label: m.t('place.name'), maxLength: OcPlace.nameMax, onChanged: m.typed)),
          line(m.t('place.once')),
          if (m.inGroup) line(m.t('place.who')),
        ],
      ],
    );
  }

  @override
  PlaceSendViewModel viewModelBuilder(BuildContext context) => PlaceSendViewModel(room: room);
}
