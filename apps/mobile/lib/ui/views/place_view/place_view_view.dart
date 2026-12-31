import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/place.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/config_service.dart';
import '../../../services/page_note_service.dart';
import '../../../services/place_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// A place somebody sent, on a map to move around in; the way there is for the phone's own maps.
class PlaceViewViewModel extends BaseViewModel with OcTexts {
  PlaceViewViewModel({required this.place});

  final OcPlace place;
  final _places = locator<PlaceService>();
  late final eye = OcMapEye(at: place, zoom: OcMapEye.near);
  bool away = false;

  ApiConfigMaps? get maps => locator<ConfigService>().config?.maps;
  String get title => place.name.isEmpty ? t('place.label') : place.name;

  void moved() {
    if (away) return;
    away = true;
    rebuildUi();
  }

  void back() {
    away = false;
    eye.go(place);
    rebuildUi();
  }

  Future<void> open() async {
    if (!await _places.open(place)) locator<PageNoteService>().say(t('place.noMaps'));
  }

  void credit() => unawaited(_places.credit());

  @override
  void dispose() {
    eye.dispose();
    super.dispose();
  }
}

class PlaceViewView extends StackedView<PlaceViewViewModel> {
  const PlaceViewView({super.key, required this.place, required this.from});

  final OcPlace place;

  /// who sent it
  final String from;

  @override
  Widget builder(BuildContext context, PlaceViewViewModel m, Widget? child) {
    final p = context.oc, maps = m.maps;
    return OcMapPage(
      header: OcHeader(title: m.t('place.label'), subtitle: m.t('place.from', {'name': from}), onBack: () => Navigator.of(context).maybePop(), backLabel: m.t('app.back')),
      map: maps == null
          ? Center(child: Icon(Icons.location_on_outlined, size: 56, color: p.action))
          : Stack(fit: StackFit.expand, children: [
              OcMap(key: const Key('place-map'), eye: m.eye, source: maps, label: '${m.t('place.map')}, ${m.title}', pin: place, onMove: m.moved, onCredit: m.credit),
              if (m.away)
                Positioned(right: OcSpace.m, bottom: OcSpace.m, child: OcIconButton(key: const Key('place-back'), over: true, icon: Icons.location_on_outlined, label: m.title, size: 48, onTap: m.back)),
            ]),
      below: [
        Text(m.title, style: OcType.heading.copyWith(color: p.ink)),
        if (place.acc case final a?) Padding(padding: const EdgeInsets.only(top: 2), child: Text(m.t('place.accuracy', {'n': OcPlace.metres(a)}), style: OcType.meta.copyWith(color: p.inkSoft))),
        const SizedBox(height: OcSpace.m),
        OcButton(key: const Key('place-open'), label: m.t('place.open'), icon: Icons.near_me_outlined, expand: true, onTap: m.open),
      ],
    );
  }

  @override
  PlaceViewViewModel viewModelBuilder(BuildContext context) => PlaceViewViewModel(place: place);
}
