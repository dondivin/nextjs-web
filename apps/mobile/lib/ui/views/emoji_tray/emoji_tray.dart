import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/config_service.dart';
import '../../../services/emoji_service.dart';
import '../../common/oc_form_model.dart' show OcTexts;
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// a part of the list: [title] is a text of the server
typedef OcEmojiSection = ({String id, IconData icon, String title, List<({OcEmojiItem? item, String char})> list});

class EmojiTrayModel extends BaseViewModel with OcTexts {
  EmojiTrayModel(this.onPick, this.onSearching);

  final ValueChanged<String> onPick;
  final ValueChanged<bool>? onSearching;
  final _emoji = locator<EmojiService>();
  final query = TextEditingController(), focus = FocusNode(), scroll = ScrollController();

  static const _icons = {
    'people': Icons.emoji_emotions_outlined,
    'animals': Icons.emoji_nature_outlined,
    'food': Icons.emoji_food_beverage_outlined,
    'activities': Icons.emoji_events_outlined,
    'travel': Icons.emoji_transportation_outlined,
    'objects': Icons.emoji_objects_outlined,
    'symbols': Icons.emoji_symbols_outlined,
    'flags': Icons.emoji_flags_outlined,
  };

  /// (the last ones used don't change places under my finger: they are read when the tray opens)
  late final List<String> _recent = List.of(_emoji.recent);
  List<OcEmojiSection> sections = const [];
  bool searching = false, _focused = false;
  List<OcEmojiItem> found = const [];

  /// the section being looked at
  int at = 0;

  /// on the way to a section that was tapped
  bool going = false;

  /// held: its skin tones are shown
  OcEmojiItem? toning;

  String? get _locale => locator<ConfigService>().config?.locale;
  String name(OcEmojiItem? e, String char) => e?.name(_locale) ?? char;
  String shown(OcEmojiItem e) => _emoji.shown(e);

  Future<void> ready() async {
    focus.addListener(() {
      if (_focused == focus.hasFocus) return;
      _focused = focus.hasFocus;
      // (the keyboard was closed without a word: back to the whole list)
      if (!_focused && query.text.trim().isEmpty) searching = false;
      onSearching?.call(_focused);
      rebuildUi();
    });
    try {
      await _emoji.load();
    } catch (_) {
      // (it is in the app: only a broken install gets here; the tray stays empty)
    }
    if (disposed) return;
    sections = [
      if (_recent.isNotEmpty) (id: 'recent', icon: Icons.schedule_rounded, title: t('app.stickers.recent'), list: [for (final c in _recent) (item: null, char: c)]),
      for (final g in _emoji.groups) (id: g.id, icon: _icons[g.id] ?? Icons.emoji_emotions_outlined, title: t('emoji.${g.id}'), list: [for (final e in g.list) (item: e, char: e.char)]),
    ];
    rebuildUi();
  }

  void pick(OcEmojiItem? e, String char) {
    final c = e == null ? char : shown(e);
    toning = null;
    onPick(c);
    unawaited(_emoji.used(c));
    rebuildUi();
  }

  void hold(OcEmojiItem e) {
    toning = e;
    rebuildUi();
  }

  Future<void> pickTone(String variant) async {
    final e = toning!;
    await _emoji.tone(e, variant);
    if (!disposed) pick(e, e.char);
  }

  void closeTones() {
    if (toning == null) return;
    toning = null;
    rebuildUi();
  }

  void startSearch() {
    searching = true;
    toning = null;
    rebuildUi();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!disposed) focus.requestFocus();
    });
  }

  void stopSearch() {
    query.clear();
    found = const [];
    searching = false;
    at = 0;
    focus.unfocus();
    rebuildUi();
  }

  void typed(String q) {
    found = _emoji.search(q);
    toning = null;
    rebuildUi();
  }

  void look(int section) {
    if (section == at) return;
    at = section;
    rebuildUi();
  }

  @override
  void dispose() {
    // (the tray can go while it has the keyboard: the chat gets its room back, once this frame is done)
    if (_focused) WidgetsBinding.instance.addPostFrameCallback((_) => onSearching?.call(false));
    query.dispose();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }
}

/// Every emoji, in sections that scroll as one list, with the last ones used first; a search; skin tones by holding one.
/// In the chat's tray it takes the keyboard's place ([onDelete]: the keyboard's delete key); a story lays it over the picture.
class EmojiTray extends StackedView<EmojiTrayModel> {
  const EmojiTray({super.key, required this.onPick, this.onDelete, this.onSearching});

  final ValueChanged<String> onPick;
  final VoidCallback? onDelete;

  /// the search box has the keyboard: only one row fits over it ([row] high, with the box)
  final ValueChanged<bool>? onSearching;

  static const _cell = 46.0;
  static double row(BuildContext context) => MediaQuery.textScalerOf(context).scale(24) + 38 + _cell + OcSpace.s;

  static double _title(BuildContext context) => MediaQuery.textScalerOf(context).scale(16) + 18;

  @override
  Widget builder(BuildContext context, EmojiTrayModel m, Widget? child) => Stack(children: [
        Column(children: [
          OcSwap(
            from: const Offset(0, .3),
            child: m.searching
                ? Padding(
                    key: const ValueKey('search'),
                    padding: const EdgeInsets.fromLTRB(OcSpace.xs, OcSpace.xs, OcSpace.m, OcSpace.xs),
                    child: Row(children: [
                      OcIconButton(key: const Key('emoji-search-close'), bare: true, icon: Icons.arrow_back_rounded, label: m.t('app.back'), onTap: m.stopSearch),
                      Expanded(child: OcSearchField(key: const Key('emoji-search'), controller: m.query, focusNode: m.focus, hint: m.t('emoji.search'), onChanged: m.typed, clearLabel: m.t('app.search.clear'))),
                    ]),
                  )
                : _Sections(m, at: m.at, onDelete: onDelete, onGo: (i) => _go(context, m, i)),
          ),
          Expanded(
            child: NotificationListener<ScrollStartNotification>(
              onNotification: (_) {
                m.closeTones();
                return false;
              },
              child: m.searching ? _results(context, m) : _all(context, m),
            ),
          ),
        ]),
        // the five tones of the one held, over the list
        Positioned(
          left: 0,
          right: 0,
          bottom: OcSpace.xs,
          child: OcSwap(
            resize: false,
            from: const Offset(0, .4),
            child: switch (m.toning) {
              final e? => Center(
                  key: ValueKey(e.char),
                  child: OcSurface(
                    key: const Key('emoji-tones'),
                    kind: OcSurfaceKind.sheet,
                    radius: 26,
                    padding: const EdgeInsets.symmetric(horizontal: OcSpace.xs, vertical: 3),
                    child: FittedBox(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final (i, v) in EmojiService.variants(e).indexed)
                          SizedBox.square(dimension: _cell, child: _Tile(v, label: '${m.name(e, v)} $i', onTap: () => m.pickTone(v))),
                      ]),
                    ),
                  ),
                ),
              null => null,
            },
          ),
        ),
      ]);

  static int _across(double width) => max(1, (width - 2 * OcSpace.s) ~/ _cell);

  /// where each section begins
  static List<double> _starts(List<OcEmojiSection> list, int across, double title) {
    var y = 0.0;
    return [
      for (final s in list)
        () {
          final here = y;
          y += title + (s.list.length / across).ceil() * _cell;
          return here;
        }(),
    ];
  }

  void _go(BuildContext context, EmojiTrayModel m, int i) {
    if (!m.scroll.hasClients) return;
    final box = context.findRenderObject()! as RenderBox, pos = m.scroll.position;
    final to = min(_starts(m.sections, _across(box.size.width), _title(context))[i], pos.maxScrollExtent), page = pos.viewportDimension;
    m.look(i);
    if (context.reduceMotion) return m.scroll.jumpTo(to);
    // (far away: it starts one page before, so it is there as fast as a near one)
    if ((to - pos.pixels).abs() > 2 * page) m.scroll.jumpTo((to > pos.pixels ? to - page : to + page).clamp(0.0, pos.maxScrollExtent));
    m.going = true;
    unawaited(m.scroll.animateTo(to, duration: OcMotion.turn, curve: OcMotion.curve).whenComplete(() => m.going = false));
  }

  Widget _all(BuildContext context, EmojiTrayModel m) => LayoutBuilder(builder: (context, box) {
        final across = _across(box.maxWidth), title = _title(context), starts = _starts(m.sections, across, title);
        return NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            // (a tap on a section has said already which one)
            if (!m.going) m.look(max(0, starts.lastIndexWhere((y) => y <= n.metrics.pixels + title)));
            return false;
          },
          child: CustomScrollView(
            key: const Key('emoji-all'),
            controller: m.scroll,
            slivers: [
              for (final s in m.sections) ...[
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: title,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: OcSpace.l),
                        child: Semantics(header: true, child: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.label.copyWith(color: context.oc.inkSoft))),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: across, mainAxisExtent: _cell),
                    itemCount: s.list.length,
                    itemBuilder: (_, i) => _tile(m, s.list[i].item, s.list[i].char),
                  ),
                ),
              ],
            ],
          ),
        );
      });

  Widget _tile(EmojiTrayModel m, OcEmojiItem? e, String char) => _Tile(
        e == null ? char : m.shown(e),
        key: ValueKey('emoji-$char'),
        label: m.name(e, char),
        onTap: () => m.pick(e, char),
        onHold: e?.toned == true ? () => m.hold(e!) : null,
      );

  /// (over the keyboard there is room for one row: it scrolls sideways)
  Widget _results(BuildContext context, EmojiTrayModel m) {
    if (m.query.text.trim().isNotEmpty && m.found.isEmpty) {
      return Center(child: Text(m.t('emoji.none'), key: const Key('emoji-none'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.meta.copyWith(color: context.oc.inkSoft)));
    }
    final list = m.query.text.trim().isEmpty ? [for (final c in m._recent) (item: null as OcEmojiItem?, char: c)] : [for (final e in m.found) (item: e as OcEmojiItem?, char: e.char)];
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight < 2 * _cell
          ? ListView.builder(
              key: const Key('emoji-found'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
              itemExtent: _cell,
              itemCount: list.length,
              itemBuilder: (_, i) => _tile(m, list[i].item, list[i].char),
            )
          : GridView.builder(
              key: const Key('emoji-found'),
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.s),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: _across(box.maxWidth), mainAxisExtent: _cell),
              itemCount: list.length,
              itemBuilder: (_, i) => _tile(m, list[i].item, list[i].char),
            ),
    );
  }

  @override
  EmojiTrayModel viewModelBuilder(BuildContext context) => EmojiTrayModel(onPick, onSearching);

  @override
  void onViewModelReady(EmojiTrayModel viewModel) => unawaited(viewModel.ready());
}

/// One emoji to choose, in a sheet with all of them: a reaction, something to stick on a photo. Null: closed without one.
/// [night]: over a dark picture.
Future<String?> showEmojiSheet(BuildContext context, {required String closeLabel, bool night = false}) => showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .38),
      barrierLabel: closeLabel,
      sheetAnimationStyle: context.reduceMotion ? AnimationStyle.noAnimation : null,
      builder: (context) => night ? Theme(data: OcTheme.nightOf(context), child: const _EmojiSheet()) : const _EmojiSheet(),
    );

class _EmojiSheet extends StatelessWidget {
  const _EmojiSheet();

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).height, keys = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keys),   // (searching: over the keyboard)
      child: Material(
        key: const Key('emoji-sheet'),
        color: context.oc.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: keys > 0 ? screen * .4 : screen * .55),
          child: Column(children: [
            const OcSheetHandle(),
            Expanded(child: EmojiTray(onPick: (e) => Navigator.of(context).pop(e))),
            SizedBox(height: keys > 0 ? 0 : MediaQuery.paddingOf(context).bottom),
          ]),
        ),
      ),
    );
  }
}

/// Search, the sections (the one being looked at in the action colour, always in sight), delete.
class _Sections extends StatefulWidget {
  const _Sections(this.m, {required this.at, required this.onGo, this.onDelete}) : super(key: const ValueKey('sections'));

  final EmojiTrayModel m;
  final int at;
  final ValueChanged<int> onGo;
  final VoidCallback? onDelete;

  @override
  State<_Sections> createState() => _SectionsState();
}

class _SectionsState extends State<_Sections> {
  final _scroll = ScrollController();
  double _each = 0;

  @override
  void didUpdateWidget(_Sections old) {
    super.didUpdateWidget(old);
    if (old.at == widget.at || !_scroll.hasClients) return;
    final pos = _scroll.position, to = (widget.at * _each - (pos.viewportDimension - _each) / 2).clamp(0.0, pos.maxScrollExtent);
    if (to == pos.pixels) return;
    context.reduceMotion ? _scroll.jumpTo(to) : unawaited(_scroll.animateTo(to, duration: OcMotion.turn, curve: OcMotion.curve));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.oc, m = widget.m;
    return SizedBox(
      height: 46,
      child: Row(children: [
        OcIconButton(key: const Key('emoji-search-start'), bare: true, icon: Icons.search_rounded, label: m.t('emoji.search'), onTap: m.startSearch),
        Expanded(
          // (all of them side by side; on a narrow phone they scroll)
          child: LayoutBuilder(
            builder: (_, box) {
              _each = max(31, box.maxWidth / max(1, m.sections.length));
              return ListView(controller: _scroll, scrollDirection: Axis.horizontal, children: [
                for (final (i, s) in m.sections.indexed)
                  SizedBox(
                    width: _each,
                    child: OcPressable(
                      key: Key('emoji-section-${s.id}'),
                      onTap: () => widget.onGo(i),
                      selected: i == widget.at,
                      label: s.title,
                      child: Center(
                        child: AnimatedContainer(
                          duration: context.motion(OcMotion.colour),
                          width: 31,
                          height: 31,
                          decoration: BoxDecoration(color: p.action.withValues(alpha: i == widget.at ? .14 : 0), shape: BoxShape.circle),
                          child: Icon(s.icon, size: 21, color: i == widget.at ? p.action : p.inkSoft),
                        ),
                      ),
                    ),
                  ),
              ]);
            },
          ),
        ),
        if (widget.onDelete case final delete?) _Delete(delete, label: m.t('emoji.delete')),
      ]),
    );
  }
}

/// The delete key: held, it goes on.
class _Delete extends StatefulWidget {
  const _Delete(this.onDelete, {required this.label});

  final VoidCallback onDelete;
  final String label;

  @override
  State<_Delete> createState() => _DeleteState();
}

class _DeleteState extends State<_Delete> {
  Timer? _again;

  void _stop() => _again?.cancel();

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerUp: (_) => _stop(),
        onPointerCancel: (_) => _stop(),
        child: OcPressable(
          key: const Key('emoji-delete'),
          label: widget.label,
          onTap: widget.onDelete,
          onLongPress: () {
            widget.onDelete();
            _again = Timer.periodic(const Duration(milliseconds: 90), (_) => widget.onDelete());
          },
          child: SizedBox.square(dimension: 46, child: Icon(Icons.backspace_outlined, size: 21, color: context.oc.inkSoft)),
        ),
      );
}

class _Tile extends StatelessWidget {
  const _Tile(this.char, {super.key, required this.label, required this.onTap, this.onHold});

  final String char, label;
  final VoidCallback onTap;
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) => OcPressable(
        onTap: onTap,
        onLongPress: onHold,
        label: label,
        child: Center(child: ExcludeSemantics(child: Text(char, textScaler: TextScaler.noScaling, maxLines: 1, style: const TextStyle(fontSize: 28, height: 1.15)))),
      );
}
