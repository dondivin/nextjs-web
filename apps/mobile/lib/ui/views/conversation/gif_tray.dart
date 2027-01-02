import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../models/gif.dart';
import '../../../models/oc_error.dart';
import '../../../models/space.dart';
import '../../../services/data_service.dart';
import '../../../services/gif_service.dart';
import '../../common/oc_form_model.dart' show OcTexts;
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

class GifTrayModel extends BaseViewModel with OcTexts {
  GifTrayModel(this.onSearching);

  final ValueChanged<bool> onSearching;
  final _gifs = locator<GifService>(), _data = locator<DataService>();
  final query = TextEditingController(), focus = FocusNode(), scroll = ScrollController();

  static const pause = Duration(milliseconds: 400);
  Timer? _typing;
  bool _searching = false;
  int _asked = 0, _page = 1;

  /// null: on their way
  List<OcGif>? gifs;

  /// the words [gifs] answer ("": the GIFs of the moment)
  String shown = '';
  String? problem;
  bool _more = false, _loadingMore = false;

  bool get light => !_data.onWifi || !_data.loads(OcFileKind.photo);

  void ready() {
    focus.addListener(() => onSearching(_searching = focus.hasFocus));
    unawaited(load());
  }

  String get _words => query.text.trim();

  void typed(String _) {
    _typing?.cancel();
    if (_words == shown && problem == null) return;
    // (each search counts at KLIPY: it is asked once the typing stops)
    _typing = Timer(pause, () => unawaited(load()));
  }

  Future<OcGifPage> _ask(String words, int page) => words.isEmpty ? _gifs.trending(page: page) : _gifs.search(words, page: page);

  Future<void> load() async {
    final words = _words, turn = ++_asked;
    gifs = null;
    problem = null;
    shown = words;
    rebuildUi();
    try {
      final r = await _ask(words, 1);
      if (turn != _asked || disposed) return;
      gifs = r.gifs;
      _more = r.more;
      _page = 1;
    } on OcError catch (e) {
      if (turn != _asked || disposed) return;
      problem = e.message ?? t('gif.err.load');
    }
    rebuildUi();
  }

  /// the end is near: the next page (an error here says nothing: coming back to the end asks again)
  Future<void> more() async {
    if (!_more || _loadingMore || gifs == null || disposed) return;
    _loadingMore = true;
    final turn = _asked;
    try {
      final r = await _ask(shown, _page + 1);
      if (turn != _asked || disposed) return;
      final had = {for (final g in gifs!) g.url};
      gifs = [...gifs!, for (final g in r.gifs) if (had.add(g.url)) g];
      _page++;
      _more = r.more;
      rebuildUi();
    } on OcError {
      // (nothing is redrawn, so it isn't asked again and again while offline)
    } finally {
      _loadingMore = false;
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    // (the tray can go while it has the keyboard: the chat gets its message box back, once this frame is done)
    if (_searching) WidgetsBinding.instance.addPostFrameCallback((_) => onSearching(false));
    query.dispose();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }
}

/// The GIFs of the sticker tray: a search box ("Search KLIPY", as KLIPY asks) over the GIFs of the moment or the ones found.
class GifTray extends StackedView<GifTrayModel> {
  const GifTray({super.key, required this.onPick, required this.onSearching});

  final ValueChanged<OcGif> onPick;

  /// the search box has the keyboard: the chat makes room
  final ValueChanged<bool> onSearching;

  @override
  Widget builder(BuildContext context, GifTrayModel m, Widget? child) {
    final p = context.oc, gifs = m.gifs, problem = m.problem;
    Widget words(String text, {bool retry = false}) => Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: OcSpace.xl),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(text, key: const Key('gif-words'), textAlign: TextAlign.center, style: OcType.meta.copyWith(color: p.inkSoft)),
              if (retry) OcButton(key: const Key('gif-retry'), label: m.t('mp.retry'), kind: OcButtonKind.plain, onTap: m.load),
            ]),
          ),
        );
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, OcSpace.s),
        child: OcSearchField(key: const Key('gif-search'), controller: m.query, focusNode: m.focus, hint: m.t('gif.search'), onChanged: m.typed, clearLabel: m.t('app.search.clear')),
      ),
      Expanded(
        child: AnimatedSwitcher(
          duration: context.motion(OcMotion.swap),
          layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [for (final b in before) IgnorePointer(child: ExcludeSemantics(child: b)), ?now]),
          child: KeyedSubtree(
            key: ValueKey((m.shown, gifs == null, problem)),
            child: problem != null
                ? words(problem, retry: true)
                : gifs == null
                ? const _Loading()
                : gifs.isEmpty
                ? words(m.shown.isEmpty ? m.t('gif.err.load') : m.t('gif.none', {'q': m.shown}), retry: m.shown.isEmpty)
                : OcGifGrid(gifs: gifs, onPick: onPick, label: m.t('gif.label'), onEnd: m.more, light: m.light),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(m.t('gif.by'), key: const Key('gif-by'), style: OcType.tiny.copyWith(color: p.inkSoft)),
      ),
    ]);
  }

  @override
  GifTrayModel viewModelBuilder(BuildContext context) => GifTrayModel(onSearching);

  @override
  void onViewModelReady(GifTrayModel viewModel) => viewModel.ready();
}

/// rows in the shape of the GIFs to come
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.m),
          child: OcSkeleton(
            child: Column(children: [
              for (final row in const [[3, 2, 3], [2, 4, 2]])
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(children: [
                    for (final (i, part) in row.indexed) ...[if (i > 0) const SizedBox(width: 4), Expanded(flex: part, child: const OcSkeletonBox(height: 104, radius: 8))],
                  ]),
                ),
            ]),
          ),
        ),
      );
}
