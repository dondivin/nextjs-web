import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';
import 'package:video_player/video_player.dart';

import '../../../services/api/generated/api_client.g.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/media_service.dart';
import '../../../services/transfer_service.dart';
import '../../../utils/gradient.dart';
import '../../common/theme/oc_surfaces.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';
import 'story_post_viewmodel.dart';

/// The story editor, full screen and dark like WhatsApp and Telegram.
///  - Text: typed big on a colour; "Aa" changes the font, the palette the colour.
///  - Photo / video: [OcMediaEditor], the editor of the chats' photos.
///  - Under it: the caption, the settings pill (who sees it · how long) and the send button.
/// Until something is picked the page is see-through: the library opens over the page I was on, not over a black one.
class StoryPostView extends StackedView<StoryPostViewModel> {
  const StoryPostView({super.key, this.start = OcStoryStart.text});

  final OcStoryStart start;

  @override
  Widget builder(BuildContext context, StoryPostViewModel m, Widget? child) => _Editor(m);

  @override
  void onViewModelReady(StoryPostViewModel viewModel) => viewModel.pick();

  @override
  StoryPostViewModel viewModelBuilder(BuildContext context) => StoryPostViewModel(start);
}

class _Editor extends StatefulWidget {
  const _Editor(this.m);
  final StoryPostViewModel m;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final _caption = TextEditingController(text: m.text);   // (kept: the bar it is in comes and goes)
  OcVideoTrimmer? _video;
  bool _rolls = false;

  StoryPostViewModel get m => widget.m;

  @override
  void initState() {
    super.initState();
    m.addListener(_modelChanged);
  }

  void _modelChanged() {
    final path = m.videoPath;
    if (path == null || _video != null) return;
    final v = _video = OcVideoTrimmer(path, seconds: m.look!.seconds, most: StoryPostViewModel.maxVideoSeconds, loops: true, onCut: m.cutTo);
    v.open().then((_) {
      final p = v.player;
      if (!mounted || p == null) return;
      m.board
        ..size = p.value.size
        ..changed();
      // (its first picture stays until the video really moves: no black in between)
      p.addListener(() {
        if (mounted && !_rolls && p.value.position > Duration.zero) setState(() => _rolls = true);
      });
      setState(() {});
    }).ignore();
  }

  @override
  void dispose() {
    m.removeListener(_modelChanged);
    _video?.dispose();
    _caption.dispose();
    super.dispose();
  }

  /// what goes out: the finished photo, or (a video) only what was put on it, see-through. At most 1080 wide: nothing gets
  /// blurry or too heavy.
  Future<OcUpload?> _paint() async {
    final video = m.look != null, b = m.board;
    final done = await b.take(width: (video ? b.size.width : b.crop.kept(b.size).width).clamp(480, 1080), over: video);
    if (done == null) return null;
    if (video) return OcUpload(bytes: done.png, filename: 'overlay.png', contentType: 'image/png');
    return (await MediaService.photoOf(done.png, done.width, done.height)).upload;
  }

  // ---- settings (who sees it, how long, answers) --------------------------------------------------------------

  Future<void> _settings() => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          insetPadding: const EdgeInsets.all(OcSpace.l),
          backgroundColor: Colors.transparent,
          child: ListenableBuilder(
            listenable: m,
            builder: (_, _) => _Settings(m, onAudience: () => _chooseAudience(dialogContext)),
          ),
        ),
      );

  Future<void> _chooseAudience(BuildContext at) async {
    final id = await showOcMenu(
      at,
      title: m.t('stories.whoSees'),
      closeLabel: m.t('stories.close'),
      actions: [
        for (final a in const [ApiStoryItemAudience.contacts, ApiStoryItemAudience.except, ApiStoryItemAudience.selected, ApiStoryItemAudience.everyone])
          OcMenuAction(id: a.wire, label: m.audienceLabel(a), icon: a == m.audience ? Icons.check_rounded : null),
      ],
    );
    if (id != null) await m.setAudience(ApiStoryItemAudience.fromJson(id));
  }

  Future<void> _closeText() async {
    if (m.sending || m.text.trim().isEmpty || await ocAskLeave(context)) m.leave();
  }

  // ---- the screen --------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final picked = m.isText || m.photo != null && m.ready || m.look != null;
    return OcPageNotes(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        // (the picker is open: the page before shows behind it. Then this one comes in with the picture on it.)
        child: AnimatedSwitcher(
          duration: context.motion(OcMotion.fade),
          switchInCurve: Curves.easeInOut,
          child: m.isText
              ? _textPage()
              : picked
                  ? OcMediaEditor(
                      board: m.board,
                      base: _picture(),
                      busy: m.sending,
                      onClose: m.leave,
                      onCrop: m.image == null ? null : m.cropPhoto,
                      bottom: _bottomBar(),
                      strip: _video == null ? null : OcVideoTrim(_video!),
                      under: 134,
                    )
                  : m.opening
                      ? Material(key: const ValueKey('opening'), color: Colors.black, child: _opening())
                      : const SizedBox.expand(key: ValueKey('picking')),
        ),
      ),
    );
  }

  Widget _textPage() => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeText();
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: false,   // (the colour keeps its place: the words and the bar come up)
          body: Stack(children: [
            Positioned.fill(child: IgnorePointer(ignoring: m.sending, child: _textStory())),
            Positioned(left: 0, right: 0, top: 0, child: _textTools()),
            Positioned(left: 0, right: 0, bottom: MediaQuery.viewInsetsOf(context).bottom, child: _bottomBar()),
          ]),
        ),
      );

  Widget _textTools() => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, 0),
          child: Row(children: [
            OcEditButton(key: const Key('story-close'), label: m.t('stories.close'), icon: Icons.close_rounded, onTap: _closeText),
            const Spacer(),
            if (!m.sending) ...[
              OcEditButton(
                key: const Key('story-font'),
                label: m.t('stories.font'),
                onTap: m.nextFont,
                child: Text('Aa', style: OcType.story(m.font, 17).copyWith(color: Colors.white)),
              ),
              const SizedBox(width: OcSpace.s),
              OcEditButton(key: const Key('story-colour'), label: m.t('stories.colour'), icon: Icons.palette_outlined, onTap: m.nextColour),
            ],
          ]),
        ),
      );

  /// a video was picked: its first picture comes in a moment
  Widget _opening() => Center(
        child: Semantics(
          button: true,
          label: m.t('up.stop'),
          child: GestureDetector(
            key: const Key('story-stop'),
            onTap: m.leave,
            child: const OcRing(part: null, size: 72, back: Colors.white12, child: Icon(Icons.close_rounded, color: Colors.white, size: 30)),
          ),
        ),
      );

  /// a text story: the colour, the text typed in the middle in its font
  Widget _textStory() {
    final g = OcGradient.parse(m.gradient);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: g, color: g == null ? context.oc.action : null),
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(OcSpace.xl, 72, OcSpace.xl, 96),
            child: TextField(
              key: const Key('story-text'),
              autofocus: true,
              onChanged: m.typed,
              maxLines: null,
              textAlign: TextAlign.center,
              maxLength: StoryPostViewModel.maxText,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              cursorColor: Colors.white,
              style: OcType.story(m.font, m.text.length > 140 ? 24 : 34).copyWith(color: Colors.white),
              decoration: InputDecoration(
                border: InputBorder.none,
                counterText: '',
                hintText: m.t('stories.typeHint'),
                hintStyle: OcType.story(m.font, 34).copyWith(color: Colors.white.withValues(alpha: .6)),
              ),
            ),
          ),
        )),
      ),
    );
  }

  /// the whole photo, or the video over its first picture
  Widget _picture() {
    final video = m.look, v = _video?.player, img = m.image;
    if (video != null) {
      return Stack(fit: StackFit.expand, children: [
        if (video.thumb.isNotEmpty) Image.memory(video.thumb, key: const Key('story-frame'), fit: BoxFit.cover, gaplessPlayback: true),
        if (v != null) AnimatedOpacity(opacity: _rolls ? 1 : 0, duration: context.motion(OcMotion.swap), child: VideoPlayer(v)),
      ]);
    }
    if (img != null) return RawImage(image: img, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    return Image.memory(Uint8List.fromList(m.photo!.upload.bytes), fit: BoxFit.cover, gaplessPlayback: true);
  }

  Widget _bottomBar() {
    final p = context.oc;
    return KeyedSubtree(
      key: const ValueKey('send'),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0x99000000)])),
        child: SafeArea(
          top: false,
          bottom: m.isText,   // (over a picture the editor keeps it above the home bar and the keyboard)
          child: Padding(
            padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, OcSpace.s),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const OcPageNoteSlot(night: true, padding: EdgeInsets.only(bottom: OcSpace.s)),
              if (!m.isText)
                Padding(
                  padding: const EdgeInsets.only(bottom: OcSpace.s),
                  child: TextField(
                    key: const Key('story-caption'),
                    controller: _caption,
                    readOnly: m.sending,
                    onChanged: m.typed,
                    maxLength: StoryPostViewModel.maxText,
                    minLines: 1,
                    maxLines: 3,
                    style: OcType.body.copyWith(color: Colors.white),
                    cursorColor: Colors.white,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: m.t('stories.captionHint'),
                      hintStyle: OcType.body.copyWith(color: Colors.white.withValues(alpha: .75)),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: .14),
                      contentPadding: const EdgeInsets.symmetric(horizontal: OcSpace.l, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              // after Share: how far it is, in words too
              OcSwap(
                child: !m.sending
                    ? null
                    : Padding(
                        key: const ValueKey('going'),
                        padding: const EdgeInsets.only(bottom: OcSpace.s),
                        child: ListenableBuilder(
                          listenable: m.moves,
                          builder: (_, _) => Text(
                            m.transferText(m.going ?? const OcTransfer(OcStep.preparing)),
                            key: const Key('story-going'),
                            textAlign: TextAlign.end,
                            style: OcType.meta.copyWith(color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                        ),
                      ),
              ),
              Row(children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OcPressable(
                      key: const Key('story-audience'),
                      onTap: m.sending ? null : _settings,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: OcSpace.m, vertical: 10),
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .4), borderRadius: BorderRadius.circular(22)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.group_outlined, color: Colors.white, size: 18),
                          const SizedBox(width: OcSpace.s),
                          Flexible(
                            child: Text(
                              '${m.audienceLine} · ${m.t('stories.hours', {'n': m.hours})}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OcType.body.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(Icons.expand_more_rounded, color: Colors.white, size: 20),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: OcSpace.m),
                Semantics(
                  button: true,
                  label: m.t('stories.share'),
                  child: OcPressable(
                    key: const Key('story-share'),
                    onTap: m.canShare
                        ? () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            m.share(paint: _paint);
                          }
                        : m.sending
                            ? () {}   // (in full colour: it says how far the story is)
                            : null,
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: m.canShare || m.sending ? p.action : p.action.withValues(alpha: .45), shape: BoxShape.circle),
                      child: OcSwap.grow(
                        resize: false,
                        child: m.sending
                            ? ListenableBuilder(key: const ValueKey('busy'), listenable: m.moves, builder: (_, _) => OcRing(part: m.going?.part, size: 44, color: p.onAction, back: Colors.transparent))
                            : Icon(Icons.send_rounded, key: const ValueKey('send'), color: p.onAction),
                      ),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The story's settings, in a dialog: who sees it, how long it stays, answers.
class _Settings extends StatelessWidget {
  const _Settings(this.m, {required this.onAudience});
  final StoryPostViewModel m;
  final VoidCallback onAudience;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    return OcSurface(
      kind: OcSurfaceKind.card,
      radius: 24,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(OcSpace.l, OcSpace.l, OcSpace.xs, OcSpace.xs),
          child: Row(children: [
            Expanded(child: Text(m.t('stories.settings'), style: OcType.heading.copyWith(color: p.ink))),
            IconButton(tooltip: m.t('stories.close'), onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: p.ink)),
          ]),
        ),
        OcListRow(
          key: const Key('story-audience-row'),
          leading: Icon(Icons.group_outlined, color: p.action),
          title: m.t('stories.whoSees'),
          subtitle: m.audienceLine,
          trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
          onTap: onAudience,
        ),
        Divider(height: 1, indent: 56, color: p.line),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen, vertical: OcSpace.m),   // (as the rows over and under it)
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.schedule_rounded, color: p.action),
              const SizedBox(width: 14),
              Expanded(child: Text(m.t('stories.lasts'), style: OcType.row.copyWith(color: p.ink))),
            ]),
            const SizedBox(height: OcSpace.s),
            Row(children: [
              for (final h in StoryPostViewModel.hoursChoices) ...[
                if (h != StoryPostViewModel.hoursChoices.first) const SizedBox(width: OcSpace.s),
                Expanded(child: Center(child: OcChip(label: m.t('stories.hours', {'n': h}), selected: m.hours == h, onTap: () => m.setHours(h)))),
              ],
            ]),
          ]),
        ),
        Divider(height: 1, indent: 56, color: p.line),
        OcListRow(
          leading: Icon(Icons.reply_rounded, color: p.action),
          title: m.t('stories.allowReplies'),
          trailing: OcSwitch(value: m.replies, onChanged: m.setReplies, label: m.t('stories.allowReplies')),
          onTap: () => m.setReplies(!m.replies),
        ),
        const SizedBox(height: OcSpace.s),
      ]),
    );
  }
}
