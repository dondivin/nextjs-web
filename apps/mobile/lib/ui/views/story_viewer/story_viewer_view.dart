import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';
import 'package:video_player/video_player.dart';

import '../../../services/api/generated/api_models.g.dart';
import '../../../utils/gradient.dart';
import '../../common/oc_media_source.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/oc_avatar.dart';
import '../../widgets/common/oc_change.dart';
import '../../widgets/common/oc_message_menu.dart';
import '../../widgets/common/oc_moving.dart';
import '../../widgets/common/oc_page_note.dart';
import 'story_viewer_viewmodel.dart';
import '../../widgets/common/oc_pressable.dart';
import '../emoji_tray/emoji_tray.dart';

/// The story viewer (V2 Gestures and Motion guide): a sheet that covers the whole screen (it slides up, the status bar
/// hides, swipe it down to close). Bars on top, one per story; tap the right side for the next one and the left side to
/// go back; hold to pause; swipe up (or the box) to answer. Swipe sideways, or go past someone's last story, and the
/// screen turns like a 3D cube (550 ms) to the next person.
class StoryViewerView extends StackedView<StoryViewerViewModel> {
  const StoryViewerView({super.key, required this.people, this.start = 0});

  /// the people of the stories row, in its order
  final List<String> people;
  final int start;

  @override
  Widget builder(BuildContext context, StoryViewerViewModel m, Widget? child) => _Viewer(m);

  @override
  StoryViewerViewModel viewModelBuilder(BuildContext context) => StoryViewerViewModel(people: people, start: start.clamp(0, math.max(0, people.length - 1)));
}

class _Viewer extends StatefulWidget {
  const _Viewer(this.m);
  final StoryViewerViewModel m;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> with SingleTickerProviderStateMixin {
  late final _pages = PageController(initialPage: widget.m.page);
  double _drag = 0, _dragFrom = 0;
  bool _down = false, _typing = false;   // (a finger moves it; the keyboard was open)
  late final AnimationController _snap;   // (let go early: back to its place)
  final _up = ValueNotifier(0);   // (swiped up: answer)

  StoryViewerViewModel get m => widget.m;

  @override
  void initState() {
    super.initState();
    _snap = AnimationController(vsync: this, duration: OcMotion.pop)..addListener(() => setState(() => _drag = _dragFrom * (1 - OcMotion.curve.transform(_snap.value))));
    // the whole screen: no status bar while stories play
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  /// Up and down are one gesture, here only: up answers, down follows the finger and closes past 120 px. With the keyboard
  /// open, down closes the keyboard and nothing else.
  void _letGo(double speed) {
    if (_typing) {
      if (speed >= 0) FocusManager.instance.primaryFocus?.unfocus();
    } else if (_drag > 120 || speed > 900) {
      return m.close();
    } else if (_drag == 0 && speed < -500) {
      _up.value++;
    }
    _dragFrom = _drag;
    setState(() => _down = false);
    if (_drag == 0) return;
    if (context.reduceMotion) {
      setState(() => _drag = 0);
    } else {
      _snap.forward(from: 0);
    }
  }

  void _go(int to) {
    if (to < 0) return;
    if (to >= m.people.length) return m.close();
    if (context.reduceMotion) {
      _pages.jumpToPage(to);
    } else {
      _pages.animateToPage(to, duration: const Duration(milliseconds: 550), curve: Curves.easeInOutCubic);
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _pages.dispose();
    _snap.dispose();
    _up.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = context.reduceMotion;
    final shrink = (1 - (_drag / 900)).clamp(.75, 1.0);
    return OcPageNotes(child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        // (the sheet lets the chats show behind it as it is swiped down)
        backgroundColor: Colors.black.withValues(alpha: (1 - _drag / 500).clamp(0, 1)),
        resizeToAvoidBottomInset: false,   // (the story keeps its place: the answer comes up over it)
        body: GestureDetector(
          onVerticalDragStart: (_) => setState(() {
            _snap.stop();
            _down = true;
            _typing = MediaQuery.viewInsetsOf(context).bottom > 0;
          }),
          onVerticalDragUpdate: (d) => _typing ? null : setState(() => _drag = math.max(0, _drag + d.delta.dy)),
          onVerticalDragEnd: (d) => _letGo(d.primaryVelocity ?? 0),
          onVerticalDragCancel: () {
            if (_down) _letGo(0);
          },
          child: Transform.translate(
            offset: Offset(0, _drag),
            child: Transform.scale(
              scale: shrink,
              child: ClipRect(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: m.people.length,
                  onPageChanged: (i) => setState(() => m.page = i),
                  itemBuilder: (_, i) {
                    final page = _PersonStories(
                      key: ValueKey(m.people[i]),
                      m: m,
                      uid: m.people[i],
                      active: i == m.page,
                      held: _down || _drag > 0,
                      up: _up,
                      onDone: () => _go(i + 1),
                      onBeforeFirst: () => _go(i - 1),
                    );
                    if (still) return page;
                    // the cube turn between people
                    return AnimatedBuilder(
                      animation: _pages,
                      child: page,
                      builder: (_, child) {
                        final pos = _pages.position.haveDimensions ? (_pages.page ?? m.page.toDouble()) : m.page.toDouble();
                        final v = (pos - i).clamp(-1.0, 1.0);
                        return Transform(
                          alignment: v > 0 ? Alignment.centerRight : Alignment.centerLeft,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .0012)
                            ..rotateY(-v * math.pi / 2),
                          // the face turning away darkens: it reads as a cube, not a flat slide (the same tree at
                          // rest and turning, so the person's player is kept and doesn't start again)
                          child: Stack(fit: StackFit.expand, children: [
                            child!,
                            IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: (v.abs() * .55).clamp(0, .55)))),
                          ]),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }
}

/// One person's stories, one after the other, with their timer.
class _PersonStories extends StatefulWidget {
  const _PersonStories({super.key, required this.m, required this.uid, required this.active, required this.held, required this.up, required this.onDone, required this.onBeforeFirst});

  final StoryViewerViewModel m;
  final String uid;

  /// [held]: under the finger, it waits
  final bool active, held;

  /// told when the page is swiped up
  final Listenable up;
  final VoidCallback onDone, onBeforeFirst;

  @override
  State<_PersonStories> createState() => _PersonStoriesState();
}

class _PersonStoriesState extends State<_PersonStories> with SingleTickerProviderStateMixin {
  late final AnimationController _timer;
  final _reply = TextEditingController();
  final _replyFocus = FocusNode();
  bool _sent = false;
  Timer? _sentTimer;
  late int _index = widget.m.startOf(widget.uid);
  VideoPlayerController? _video;
  bool _held = false;
  bool get _waits => _held || widget.held || _replyFocus.hasFocus;
  String? _failed;   // (the story that couldn't be had)
  int _run = 0;   // (an old load finishing late is ignored)

  StoryViewerViewModel get m => widget.m;
  List<ApiStoryItem> get _items => m.items(widget.uid);
  ApiStoryItem? get _item => _index >= 0 && _index < _items.length ? _items[_index] : null;
  bool get _mine => m.isMine(widget.uid);

  @override
  void initState() {
    super.initState();
    // (made here: a story that is already gone never starts it, and closing it must still work)
    _timer = AnimationController(vsync: this)..addStatusListener(_ended);
    _replyFocus.addListener(() => _replyFocus.hasFocus ? _pause() : _resume());
    widget.up.addListener(_swipedUp);
    if (widget.active) WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  /// any emoji as the reaction (the story waits behind the sheet)
  Future<void> _more(ApiStoryItem item) async {
    _held = true;
    _pause();
    final e = await showEmojiSheet(context, closeLabel: m.t('stories.close'), night: true);
    if (!mounted) return;
    _held = false;
    if (e != null) m.react(item, e);
    _resume();
  }

  void _swipedUp() {
    if (widget.active && !_mine && (_item?.replies ?? false)) _replyFocus.requestFocus();
  }

  @override
  void didUpdateWidget(_PersonStories old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _start();
    if (!widget.active && old.active) _stop();
    if (widget.active && old.active && widget.held != old.held) widget.held ? _pause() : _resume();
  }

  void _ended(AnimationStatus s) {
    if (s == AnimationStatus.completed) _next();
  }

  Future<void> _start() async {
    if (!mounted || !widget.active) return;
    final item = _item;
    if (item == null) return widget.onDone();   // (all gone meanwhile)
    final run = ++_run;
    _timer
      ..stop()
      ..value = 0
      ..duration = m.lengthOf(item);
    await _disposeVideo();
    if (!mounted) return;
    try {
      final url = item.kind == ApiMessageStoryKind.text ? null : await m.bring(item);
      if (!mounted || run != _run) return;
      if (item.kind == ApiMessageStoryKind.photo && url != null) {
        await precacheImage(OcMediaSource.image(url), context);
      } else if (item.kind == ApiMessageStoryKind.video && url != null) {
        final v = OcMediaSource.video(url);
        _video = v;
        await v.initialize();
        if (v.value.duration > Duration.zero) _timer.duration = v.value.duration;
        if (!mounted || run != _run) return;
        if (!_waits) unawaited(v.play());
      }
    } catch (_) {
      // can't load: shown as it is (a broken picture), the timer still runs
      if (run == _run) _failed = item.id;
    }
    if (!mounted || run != _run || !widget.active) return;
    setState(() {});
    m.watched(item);
    if (!_waits) unawaited(_timer.forward());
    _preloadNext();
  }

  void _preloadNext() {
    final i = _index + 1;
    if (i < _items.length && _items[i].kind == ApiMessageStoryKind.photo) {
      unawaited(m.bring(_items[i]).then((u) {
        if (u != null && mounted) return precacheImage(OcMediaSource.image(u), context);
      }).catchError((Object _) {}));
    }
  }

  void _stop() {
    _run++;
    _timer.stop();
    unawaited(_disposeVideo());
  }

  Future<void> _disposeVideo() async {
    final v = _video;
    _video = null;
    await v?.dispose();
  }

  void _pause() {
    _timer.stop();
    unawaited(_video?.pause());
  }

  void _resume() {
    if (!widget.active || _waits || _timer.isCompleted) return;
    unawaited(_timer.forward());
    unawaited(_video?.play());
  }

  void _next() {
    if (_index + 1 < _items.length) {
      setState(() => _index++);
      unawaited(_start());
    } else {
      _stop();
      widget.onDone();
    }
  }

  void _back() {
    if (_index > 0) {
      setState(() => _index--);
      unawaited(_start());
    } else if (_timer.value > .15) {
      unawaited(_start());   // the first one again
    } else {
      widget.onBeforeFirst();
    }
  }

  Future<void> _menu(ApiStoryItem item) async {
    _pause();
    final id = await showOcMenu(
      context,
      closeLabel: m.t('stories.close'),
      actions: _mine
          ? [OcMenuAction(id: 'delete', label: m.t('stories.delete'), icon: Icons.delete_outline_rounded, danger: true)]
          : [
              OcMenuAction(
                id: 'mute',
                label: m.t(m.muted(widget.uid) ? 'stories.unmute' : 'stories.mute'),
                icon: m.muted(widget.uid) ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              ),
            ],
    );
    if (!mounted) return;
    if (id == 'delete') {
      if (await m.delete(item)) {
        if (!mounted) return;
        if (_items.isEmpty) return widget.onDone();
        setState(() => _index = _index.clamp(0, _items.length - 1));
        return unawaited(_start());
      }
    } else if (id == 'mute') {
      await m.toggleMute(widget.uid);
    }
    _resume();
  }

  Future<void> _send(ApiStoryItem item) async {
    final text = _reply.text;
    if (await m.reply(item, text)) {
      if (!mounted) return;
      _reply.clear();
      _replyFocus.unfocus();
      // the button says it went, for a moment
      setState(() => _sent = true);
      _sentTimer?.cancel();
      _sentTimer = Timer(const Duration(seconds: 2), () => setState(() => _sent = false));
    }
  }

  @override
  void dispose() {
    widget.up.removeListener(_swipedUp);
    _run++;
    _sentTimer?.cancel();
    _timer.dispose();
    _video?.dispose();
    _reply.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final p = context.oc;
    if (item == null) return const ColoredBox(color: Colors.black);
    final caption = item.kind == ApiMessageStoryKind.text ? '' : item.text.trim();
    final canReply = !_mine && item.replies;
    return ColoredBox(
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        // the story
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => d.localPosition.dx < MediaQuery.sizeOf(context).width / 3 ? _back() : _next(),
          onLongPressStart: (_) {
            _held = true;
            _pause();
          },
          onLongPressEnd: (_) {
            _held = false;
            _resume();
          },
          child: Semantics(
            label: item.kind == ApiMessageStoryKind.text ? item.text : caption,
            image: item.kind != ApiMessageStoryKind.text,
            child: _Body(item: item, url: m.filesOf(item)?.url, thumb: m.filesOf(item)?.thumb, overlay: m.filesOf(item)?.overlay, video: _video, failed: _failed == item.id),
          ),
        ),
        Center(child: OcMovingMark(moving: m.moving(item))),
        // the bars and who posted it
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.s, OcSpace.s, OcSpace.xs, 0),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _Bars(count: _items.length, index: _index, timer: _timer),
              const SizedBox(height: OcSpace.s),
              Row(children: [
                const SizedBox(width: OcSpace.xs),
                OcAvatar(name: m.chat.realName(widget.uid), gradient: m.gradient(widget.uid), photo: m.photo(widget.uid), size: 36),
                const SizedBox(width: OcSpace.s),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Flexible(child: Text(m.name(widget.uid), maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(color: Colors.white, fontWeight: FontWeight.w700))),
                      if (m.muted(widget.uid)) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.visibility_off_outlined, key: const Key('story-muted'), size: 16, color: Colors.white.withValues(alpha: .8), semanticLabel: m.t('stories.mutedToast', {'name': m.name(widget.uid)})),
                      ],
                    ]),
                    Text(m.ago(item), style: OcType.meta.copyWith(color: Colors.white.withValues(alpha: .8))),
                  ]),
                ),
                IconButton(
                  tooltip: m.t('chat.moreActions'),
                  onPressed: () => _menu(item),
                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                ),
                IconButton(tooltip: m.t('stories.close'), onPressed: m.close, icon: const Icon(Icons.close_rounded, color: Colors.white)),
              ]),
            ]),
          ),
        ),
        // the caption, the answer box, my views
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
          child: DecoratedBox(
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xB3000000)])),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.xl, OcSpace.l, OcSpace.m),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (widget.active) const OcPageNoteSlot(night: true, padding: EdgeInsets.only(bottom: OcSpace.m)),
                  if (caption.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: OcSpace.m),
                      child: Text(caption, textAlign: TextAlign.center, style: OcType.body.copyWith(color: Colors.white, height: 1.4)),
                    ),
                  if (_mine)
                    TextButton.icon(
                      key: const Key('story-views'),
                      onPressed: () async {
                        _pause();
                        unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));   // (an ordinary page: the clock is back)
                        await m.openViewers(item);
                        if (!mounted) return;
                        unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
                        _resume();
                      },
                      icon: const Icon(Icons.visibility_outlined, color: Colors.white),
                      label: Text(m.t('stories.views', {'n': item.views ?? 0}), style: OcType.body.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                    )
                  else if (canReply) ...[
                    Row(children: [
                      // (my own, when it is another one, before the +)
                      for (final e in [...StoryViewerViewModel.reactions, if ((item.reaction ?? '').isNotEmpty && !StoryViewerViewModel.reactions.contains(item.reaction)) item.reaction!])
                        Expanded(child: Semantics(
                          button: true,
                          selected: item.reaction == e,
                          child: InkResponse(
                            onTap: () => m.react(item, e),
                            radius: 28,
                            child: SizedBox.square(
                              dimension: 44,
                              // (mine stands on a light disc and is bigger: that is how it says it was sent)
                              child: AnimatedContainer(
                                duration: context.motion(OcMotion.pop),
                                curve: OcMotion.curve,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: item.reaction == e ? .28 : 0)),
                                child: AnimatedScale(scale: item.reaction == e ? 1.12 : 1, duration: context.motion(OcMotion.pop), curve: OcMotion.curve, child: Text(e, style: const TextStyle(fontSize: 26))),
                              ),
                            ),
                          ),
                        )),
                      Expanded(
                        child: OcPressable(
                          key: const Key('story-react-more'),
                          onTap: () => _more(item),
                          label: m.t('react.more'),
                          child: SizedBox(
                            height: 44,
                            child: Center(child: Container(width: 34, height: 34, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white24), child: const Icon(Icons.add_rounded, size: 22, color: Colors.white))),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: OcSpace.s),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          key: const Key('story-reply'),
                          controller: _reply,
                          focusNode: _replyFocus,
                          maxLength: 4000,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(item),
                          style: OcType.body.copyWith(color: Colors.white),
                          cursorColor: Colors.white,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: m.t('stories.replyHint', {'name': m.chat.nameOf(widget.uid).split(' ').first}),
                            hintStyle: OcType.body.copyWith(color: Colors.white.withValues(alpha: .75)),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: .14),
                            contentPadding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: Colors.white.withValues(alpha: .4))),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: Colors.white.withValues(alpha: .4))),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: const BorderSide(color: Colors.white)),
                          ),
                        ),
                      ),
                      const SizedBox(width: OcSpace.s),
                      IconButton.filled(
                        key: const Key('story-send'),
                        tooltip: _sent ? m.t('stories.replySent') : m.t('fwd.send'),
                        style: IconButton.styleFrom(backgroundColor: p.action, minimumSize: const Size.square(48)),
                        onPressed: () => _send(item),
                        icon: OcChange.pop(value: _sent, child: Icon(_sent ? Icons.check_rounded : Icons.send_rounded, color: p.onAction)),
                      ),
                    ]),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The story itself: a photo, a video, or text on its colour.
class _Body extends StatelessWidget {
  const _Body({required this.item, required this.url, required this.thumb, required this.video, this.overlay, this.failed = false});

  /// it couldn't be downloaded
  final bool failed;

  final ApiStoryItem item;
  final String? url, thumb, overlay;
  final VideoPlayerController? video;

  @override
  Widget build(BuildContext context) {
    switch (item.kind) {
      case ApiMessageStoryKind.text:
        final g = OcGradient.parse(item.gradient);
        return DecoratedBox(
          decoration: BoxDecoration(gradient: g, color: g == null ? context.oc.action : null),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.xl),
              child: Text(
                item.text,
                textAlign: TextAlign.center,
                style: OcType.story(item.font?.wire, item.text.length > 140 ? 24 : 34).copyWith(color: Colors.white),
              ),
            ),
          ),
        );
      case ApiMessageStoryKind.video:
        final v = video;
        if (v == null || !v.value.isInitialized) {
          // its first frame while it loads
          return thumb == null ? const SizedBox.shrink() : Image(image: OcMediaSource.image(thumb!), fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
        }
        final over = overlay;
        return Center(
          child: AspectRatio(
            aspectRatio: v.value.aspectRatio,
            child: over == null
                ? VideoPlayer(v)
                // what its author drew, wrote and stuck on it, over it
                : Stack(fit: StackFit.expand, children: [VideoPlayer(v), Image(image: OcMediaSource.image(over), fit: BoxFit.fill, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink())]),
          ),
        );
      case ApiMessageStoryKind.photo:
        const broken = Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48));
        if (url == null) return failed ? broken : const SizedBox.shrink();
        return Image(
          image: OcMediaSource.image(url!),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => broken,
        );
      case ApiMessageStoryKind.unknown:
        return const SizedBox.shrink();
    }
  }
}

/// One bar per story: watched full, the one now filling with its timer, the rest empty.
class _Bars extends StatelessWidget {
  const _Bars({required this.count, required this.index, required this.timer});

  final int count, index;
  final Animation<double> timer;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 3,
                child: i == index
                    ? AnimatedBuilder(
                        animation: timer,
                        builder: (_, _) => LinearProgressIndicator(value: timer.value, minHeight: 3, backgroundColor: Colors.white.withValues(alpha: .35), color: Colors.white),
                      )
                    : ColoredBox(color: i < index ? Colors.white : Colors.white.withValues(alpha: .35)),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}
