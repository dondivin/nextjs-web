import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../models/chat_room.dart';
import '../../../models/place.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/config_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/place_service.dart';
import '../../common/oc_form_model.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// Send a location: where I am, or any place I put the pin on (the map moves under it) or search for. The page gives back the place;
/// nothing is sent before Send. Without the phone's permission it still picks a place, only not mine.
class PlaceSendViewModel extends ReactiveViewModel with OcTexts {
  PlaceSendViewModel({required this.room});

  final String room;
  final chat = locator<ChatService>();
  final _places = locator<PlaceService>();
  final name = TextEditingController(), words = TextEditingController();
  final eye = OcMapEye();

  /// where the phone is, once it has said so
  OcPlace? me;

  /// under the pin; null: nothing picked yet
  OcPlace? place;

  /// the pin is where I am, not on a place I moved it to
  bool atMe = false;
  OcPlaceProblem? problem;
  bool finding = false;

  /// what the search found; null: no search on
  List<OcFoundPlace>? found;
  bool searching = false;

  /// why it can't be sent (shown after Send)
  String? refusal;
  bool _typed = false, _closed = false;

  /// the map is moving under the pin: [place] is still the one before
  bool _moving = false;
  Timer? _wait, _type;
  int _turn = 0, _search = 0;

  @override
  List<ListenableServiceMixin> get listenableServices => [chat];

  /// null: this server has no maps, only my own place can be sent
  ApiConfigMaps? get maps => locator<ConfigService>().config?.maps;
  String get _locale => locator<ConfigService>().locale;
  bool get inGroup => OcRoomIds.pmUid(room) == null;

  /// at the start: straight to where I am, when the phone lets me or can be asked
  Future<void> init() async {
    if (await _places.allowed() || await locator<PermissionService>().status(OcPermission.location) == OcPermissionState.ask) await mine();
  }

  /// "My location"
  Future<void> mine() async {
    if (finding || !await locator<PermissionFlow>().ensure(OcPermission.location) || _closed) return;
    final turn = ++_turn;
    finding = true;
    problem = null;
    rebuildUi();
    final r = await _places.here();
    if (_closed) return;
    finding = false;
    problem = r.problem;
    me = r.place ?? me;
    // (I moved the map meanwhile: it stays where I put it)
    if (r.place != null && turn == _turn) {
      eye.go(r.place!);
      _pick(r.place!, mine: true);
    }
    rebuildUi();
  }

  void _pick(OcPlace p, {bool mine = false, String? called}) {
    place = p;
    _moving = false;
    atMe = mine;
    refusal = null;
    problem = null;
    if (!_typed) name.text = called == null ? '' : _cut(called);
    rebuildUi();
    if (called == null) _street(p);
  }

  static String _cut(String s) => String.fromCharCodes(s.runes.take(OcPlace.nameMax));

  /// the street there becomes its name, unless I have typed one
  Future<void> _street(OcPlace p) async {
    final turn = _turn, street = await _places.street(p, _locale);
    if (_closed || _typed || street == null || turn != _turn) return;
    name.text = _cut(street);
    rebuildUi();
  }

  /// a finger is on the map: the old name is no longer the name of what is under the pin
  void moving() {
    _turn++;
    _moving = true;
    _wait?.cancel();
    if (!_typed && name.text.isNotEmpty) name.text = '';
    if (atMe) atMe = false;
    rebuildUi();
  }

  void moved() {
    _moving = false;
    place = eye.place;
    problem = null;
    rebuildUi();
    _wait?.cancel();
    // (the phone's maps don't like to be asked for every little move)
    _wait = Timer(const Duration(milliseconds: 450), () => _pick(eye.place));
  }

  void search(String s) {
    _type?.cancel();
    final turn = ++_search, q = s.trim();
    if (q.length < 2) {
      searching = false;
      found = null;
      return rebuildUi();
    }
    searching = true;
    rebuildUi();
    _type = Timer(const Duration(milliseconds: 450), () async {
      final got = await _places.find(q, _locale, near: place ?? me);
      if (_closed || turn != _search) return;
      searching = false;
      found = got;
      rebuildUi();
    });
  }

  void choose(OcFoundPlace x) {
    _turn++;
    _wait?.cancel();
    words.clear();
    search('');
    _typed = false;
    eye.go(x.place);
    _pick(x.place, called: [x.place.name, x.address].where((s) => s.isNotEmpty).join(', '));
  }

  void typed(String s) {
    _typed = s.trim().isNotEmpty;
    refusal = null;
    rebuildUi();
  }

  void credit() => unawaited(_places.credit());

  void send() {
    final p = _moving ? eye.place : place, n = name.text.trim();
    if (p == null) return;
    refusal = n.isEmpty ? null : n.length > OcPlace.nameMax ? t('chat.err.tooLong', {'n': OcPlace.nameMax}) : chat.problem(room, n);
    if (refusal != null) return rebuildUi();
    locator<NavigationService>().back(result: p.named(n));
  }

  @override
  void dispose() {
    _closed = true;
    _wait?.cancel();
    _type?.cancel();
    name.dispose();
    words.dispose();
    eye.dispose();
    super.dispose();
  }
}

class PlaceSendView extends StackedView<PlaceSendViewModel> {
  const PlaceSendView({super.key, required this.room});

  final String room;

  @override
  void onViewModelReady(PlaceSendViewModel viewModel) => viewModel.init();

  @override
  Widget builder(BuildContext context, PlaceSendViewModel m, Widget? child) {
    final p = context.oc, place = m.place, maps = m.maps, results = m.searching || m.found != null;
    // what the pin is on, or why there is none
    final (IconData icon, String says, Color ink) = switch (m) {
      _ when m.problem != null => (Icons.location_off_outlined, m.t(m.problem == OcPlaceProblem.off ? 'place.off' : 'place.notFound'), p.ink),
      _ when m.finding && place == null => (Icons.location_searching_rounded, m.t('place.finding'), p.ink),
      _ when place == null => (Icons.location_on_outlined, maps == null ? m.t('app.perm.location.offBody') : m.t('place.move'), p.ink),
      _ when m.atMe => (Icons.my_location_rounded, place.acc == null ? m.t('place.here') : m.t('place.hereAcc', {'n': OcPlace.metres(place.acc!)}), p.ink),
      _ => (Icons.location_on_outlined, m.t('place.pin'), p.ink),
    };
    return OcMapPage(
      header: OcHeader(title: m.t('place.choose'), subtitle: m.t('app.sendTo', {'name': m.chat.titleOf(room)}), onBack: () => Navigator.of(context).maybePop(), backLabel: m.t('app.back')),
      search: maps == null ? null : OcSearchField(key: const Key('place-search'), controller: m.words, hint: m.t('place.search'), onChanged: m.search, clearLabel: m.t('app.search.clear')),
      map: Stack(fit: StackFit.expand, children: [
        // (out of sight while places are listed: they are on the page itself)
        Offstage(offstage: results, child: Stack(fit: StackFit.expand, children: [
          if (maps == null)
            Center(child: OcPulse(live: m.finding, child: Icon(icon, size: 56, color: p.action)))
          else ...[
            OcMap(key: const Key('place-map'), eye: m.eye, source: maps, label: m.t('place.map'), me: m.me, aim: true, onMove: m.moving, onMoved: m.moved, onCredit: m.credit),
            Positioned(
              right: OcSpace.m,
              bottom: OcSpace.m,
              child: OcPulse(live: m.finding, child: OcIconButton(key: const Key('place-mine'), over: true, icon: Icons.my_location_rounded, label: m.t('place.mine'), size: 48, onTap: m.mine)),
            ),
          ],
        ])),
        if (results) _results(context, m),
      ]),
      below: results
          ? const []
          : [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 22, color: p.action),
                const SizedBox(width: OcSpace.s),
                Expanded(child: Text(says, key: const Key('place-state'), style: OcType.body.copyWith(color: ink))),
              ]),
              const SizedBox(height: OcSpace.m),
              if (place != null) ...[
                OcTextField(key: const Key('place-name'), controller: m.name, label: m.t('place.name'), maxLength: OcPlace.nameMax, onChanged: m.typed),
                const SizedBox(height: OcSpace.s),
                Text([m.t('place.still'), if (m.inGroup) m.t('place.who')].join(' '), style: OcType.meta.copyWith(color: p.inkSoft)),
                const SizedBox(height: OcSpace.m),
              ],
              if (m.refusal case final why?) ...[
                Text(why, key: const Key('place-error'), textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.bad)),
                const SizedBox(height: OcSpace.s),
              ],
              if (place == null && (m.problem != null || maps == null && !m.finding))
                OcButton(key: const Key('place-retry'), label: m.problem == null ? m.t('place.mine') : m.t('place.retry'), icon: m.problem == null ? Icons.my_location_rounded : Icons.refresh_rounded, expand: true, onTap: m.mine)
              else
                OcButton(key: const Key('place-send'), label: m.t('place.send'), icon: Icons.send_rounded, expand: true, onTap: place == null ? null : m.send),
            ],
    );
  }

  Widget _results(BuildContext context, PlaceSendViewModel m) {
    final p = context.oc, found = m.found;
    if (m.searching && found == null) return Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.all(OcSpace.xl), child: OcPulse(child: Icon(Icons.search_rounded, size: 32, color: p.action))));
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: OcSpace.xl),
      children: [
        if (found!.isEmpty) OcInset(Text(m.t('place.none'), key: const Key('place-none'), style: OcType.body.copyWith(color: p.inkSoft))),
        for (final (i, x) in found.indexed)
          OcListRow(
            key: Key('place-found-$i'),
            leading: Icon(Icons.location_on_outlined, color: p.action),
            title: x.place.name.isEmpty ? x.address : x.place.name,
            subtitle: x.place.name.isEmpty || x.address.isEmpty ? null : x.address,
            onTap: () {
              FocusScope.of(context).unfocus();
              m.choose(x);
            },
          ),
      ],
    );
  }

  @override
  PlaceSendViewModel viewModelBuilder(BuildContext context) => PlaceSendViewModel(room: room);
}
