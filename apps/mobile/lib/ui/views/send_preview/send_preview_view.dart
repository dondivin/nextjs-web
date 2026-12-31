import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../app/app.locator.dart';
import '../../../models/video_cut.dart';
import '../../../services/config_service.dart';
import '../../../services/media_service.dart';
import '../../../utils/format.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/widgets.dart';

/// A video or a document that was just picked, before it goes: seen (a video played and cut), with a caption, then Send. Photos
/// have their editor. Gives back [OcToSend]; null: not sent.
class SendPreviewView extends StatefulWidget {
  const SendPreviewView({super.key, this.video, this.look, this.document, this.caption = '', this.to = ''});

  /// the video's file, and what it looks like
  final String? video;
  final OcVideoLook? look;
  final OcPickedDoc? document;
  final String caption;

  /// the chat it goes to
  final String to;

  @override
  State<SendPreviewView> createState() => _SendPreviewViewState();
}

class _SendPreviewViewState extends State<SendPreviewView> {
  late final _caption = TextEditingController(text: widget.caption);
  OcVideoTrimmer? _video;
  bool _sent = false;

  String _t(String key) => locator<ConfigService>().t(key);

  @override
  void initState() {
    super.initState();
    if (widget.video case final path?) _video = OcVideoTrimmer(path, seconds: widget.look?.seconds ?? 0, most: MediaService.maxVideoSeconds)..open();
  }

  @override
  void dispose() {
    _video?.dispose();
    _caption.dispose();
    super.dispose();
  }

  void _send() {
    if (_sent) return;
    _sent = true;
    final v = _video;
    v?.player?.pause();
    Navigator.of(context).pop(OcToSend(caption: _caption.text.trim(), cut: v == null || v.seconds <= 0 || v.cut.keepsAll(v.seconds) ? null : v.cut));
  }

  Widget _picture(OcVideoTrimmer trim) {
    final v = trim.player, look = widget.look;
    final still = look == null || look.thumb.isEmpty ? const SizedBox.shrink() : Image.memory(look.thumb, fit: BoxFit.contain, gaplessPlayback: true);
    if (v == null) return Center(child: still);
    return ValueListenableBuilder(
      valueListenable: v,
      builder: (context, now, video) => Semantics(
        button: true,
        label: _t(now.isPlaying ? 'voice.pause' : 'up.play'),
        child: GestureDetector(
          key: const Key('preview-video'),
          behavior: HitTestBehavior.opaque,
          onTap: () => MediaQuery.viewInsetsOf(context).bottom > 0 ? FocusScope.of(context).unfocus() : trim.toggle(),
          child: Stack(alignment: Alignment.center, children: [
            video!,
            IgnorePointer(
              child: AnimatedOpacity(
                // (under a finger on the strip the picture is what counts)
                opacity: now.isPlaying || trim.held ? 0 : 1,
                duration: context.motion(OcMotion.swap),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
                ),
              ),
            ),
          ]),
        ),
      ),
      child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v)),
    );
  }

  Widget _file(OcPickedDoc d) {
    final dot = d.name.lastIndexOf('.'), kind = dot < 0 ? '' : d.name.substring(dot + 1).toUpperCase(), size = OcFormat.size(d.upload.bytes.length);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(OcSpace.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.description_outlined, color: Colors.white70, size: 72),
            const SizedBox(height: OcSpace.l),
            Text(d.name, key: const Key('preview-name'), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: OcType.heading.copyWith(color: Colors.white)),
            const SizedBox(height: OcSpace.xs),
            Text(kind.isEmpty ? size : '$kind · $size', style: OcType.meta.copyWith(color: Colors.white70)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = _video;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ocBars(dark: true),
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,   // (the picture keeps its place: the bar comes up over it)
        body: Stack(children: [
          Positioned.fill(
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(top: v == null ? 60 : 60 + OcVideoTrim.height + 20, bottom: 84),
                child: v == null ? _file(widget.document!) : ListenableBuilder(listenable: v, builder: (_, _) => _picture(v)),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.l, 0),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  OcEditButton(key: const Key('preview-close'), label: _t('md.close'), icon: Icons.close_rounded, onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: OcSpace.m),
                  Expanded(child: Text(widget.to, maxLines: 1, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(color: Colors.white, fontWeight: FontWeight.w700))),
                ]),
                if (v != null) Padding(padding: const EdgeInsets.only(top: OcSpace.s), child: OcVideoTrim(v)),
              ]),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: OcOverKeyboard(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(OcSpace.m, OcSpace.s, OcSpace.m, OcSpace.m),
                child: OcCaptionBar(controller: _caption, hint: _t('app.edit.caption'), sendLabel: _t('chat.sendAria'), onSend: _send),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
