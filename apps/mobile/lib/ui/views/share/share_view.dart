import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../../services/share_service.dart';
import '../../common/theme/oc_theme.dart';
import '../../common/theme/oc_tokens.dart';
import '../../common/theme/oc_type.dart';
import '../../widgets/common/oc_chat_picker.dart';
import '../../widgets/common/widgets.dart';
import 'share_viewmodel.dart';

/// Send to, full screen (opened by sharing into TalkBie from another app): what is shared, a message with it, the
/// chats with a tick, "Send (2)" at the bottom.
class ShareView extends StackedView<ShareViewModel> {
  const ShareView({super.key, required this.shared});

  final OcShared shared;

  @override
  Widget builder(BuildContext context, ShareViewModel m, Widget? child) {
    final p = context.oc;
    final quiet = OcType.meta.copyWith(color: p.inkSoft);
    final link = m.link;
    return OcPage(
      back: () => Navigator.of(context).maybePop(),
      backLabel: m.t('app.back'),
      title: m.t('share.title'),
      gap: OcSpace.m,
      actions: [OcButton(key: const Key('share-send'), label: m.sendLabel, icon: Icons.send_rounded, expand: true, onTap: m.canSend ? m.send : null)],
      children: [
        if (m.reading)
          OcInset(Row(children: [
            OcRing(part: m.part > 0 ? m.part : null, size: 28, color: p.action, back: Colors.transparent),
            const SizedBox(width: OcSpace.s),
            Expanded(child: Text(m.t('share.reading'), style: quiet)),
          ])),
        if (m.items case final items? when items.isNotEmpty)
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: OcSpace.screen),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: OcSpace.s),
              itemBuilder: (_, i) => _Item(items[i], video: m.t('share.video'), photo: m.t('share.photo')),
            ),
          ),
        if (m.problem case final why?) OcInset(Text(why, key: const Key('share-problem'), style: OcType.meta.copyWith(color: p.bad))),
        if (link != null)
          OcInset(OcLinkCard(compact: true, title: link.title ?? link.site ?? link.url, text: link.desc, site: Uri.tryParse(link.url)?.host.replaceFirst('www.', ''), image: link.image, width: link.w, height: link.h)),
        if (!m.nothing) ...[
          OcInset(OcTextField(key: const Key('share-text'), controller: m.text, hint: m.t('share.message'), maxLines: 4, onChanged: (_) => m.rebuildUi())),
          OcChatPicker(picks: m, empty: m.emptyText),
        ],
      ],
    );
  }

  @override
  ShareViewModel viewModelBuilder(BuildContext context) => ShareViewModel(shared: shared);

  @override
  void onViewModelReady(ShareViewModel viewModel) => viewModel.start();
}

/// One shared file: the photo, the video's first frame, or the document's name.
class _Item extends StatelessWidget {
  const _Item(this.item, {required this.video, required this.photo});

  final OcSharedItem item;
  final String video, photo;

  @override
  Widget build(BuildContext context) {
    final p = context.oc;
    final doc = item.doc;
    if (doc != null) {
      return Container(
        width: 220,
        padding: const EdgeInsets.symmetric(horizontal: OcSpace.m),
        decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(OcShapes.softRadius)),
        child: Row(children: [
          Icon(Icons.description_outlined, size: 26, color: p.action),
          const SizedBox(width: OcSpace.s),
          Expanded(child: Text(doc.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: OcType.body.copyWith(color: p.ink))),
        ]),
      );
    }
    final bytes = item.photo?.upload.bytes ?? item.video!.thumb.bytes;
    return Semantics(
      label: item.video == null ? photo : video,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(OcShapes.softRadius),
        child: SizedBox(
          width: 84,
          height: 84,
          child: Stack(fit: StackFit.expand, children: [
            ColoredBox(color: p.soft),
            if (bytes.isNotEmpty) Image.memory(bytes is Uint8List ? bytes : Uint8List.fromList(bytes), fit: BoxFit.cover, cacheWidth: 252, excludeFromSemantics: true, errorBuilder: (_, _, _) => Icon(Icons.image_outlined, color: p.inkSoft)),
            if (item.video != null) const Center(child: Icon(Icons.play_circle_fill_rounded, size: 32, color: Colors.white)),
          ]),
        ),
      ),
    );
  }
}
