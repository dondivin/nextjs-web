import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/oc_error.dart';
import '../../../services/api/oc_watch.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/share_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/links.dart';
import '../../common/oc_chat_picks.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// Send to: what another app shared, a message with it, up to 5 chats. One chat: it opens, with what was sent.
class ShareViewModel extends ReactiveViewModel with OcTexts, OcChatPicks {
  ShareViewModel({required this.shared}) {
    text.text = shared.text;
  }

  final OcShared shared;
  final text = TextEditingController();
  final _share = locator<ShareService>();

  /// null while the files are being made ready
  List<OcSharedItem>? items;

  /// why a file is left out, or why nothing can be sent
  String? problem;

  /// the page of the shared link, as in a chat
  ApiMessagePreview? link;

  bool _sent = false, _gone = false;
  bool get reading => items == null;

  /// how far the files are with being made ready (0–1)
  double part = 0;
  final _watch = OcWatch();
  bool get hasFiles => shared.files > 0;

  /// nothing left to send: every file was refused
  bool get nothing => hasFiles && items != null && items!.isEmpty;

  Future<void> start() async {
    unawaited(_loadLink());
    final r = await _share.read(shared, watch: _watch, onPart: (p) {
      if (_gone) return;
      part = p;
      rebuildUi();
    });
    if (_gone) return;
    items = r.items;
    problem = r.problem;
    rebuildUi();
  }

  Future<void> _loadLink() async {
    final at = hasFiles ? null : OcLinks.uri(OcLinks.first(shared.text) ?? '');
    if (at == null) return;
    try {
      final p = await chat.linkPreview('$at');
      if (_gone || p == null) return;
      link = ApiMessagePreview.fromJson({...p.toJson(), 'url': '$at'});
      rebuildUi();
    } on OcError {
      // (no preview: the link goes on its own)
    }
  }

  @override
  String get maxKey => 'share.max';

  /// photos and files: only the chats that take them
  @override
  bool leavesOut(String room) => hasFiles && !chat.canAttach(room);

  String get emptyText => t(hasFiles ? 'share.noChatsFiles' : 'share.noChats');

  bool get canSend => !reading && !nothing && picked.isNotEmpty && (hasFiles || text.text.trim().isNotEmpty);

  Future<void> send() async {
    if (!canSend || _sent) return;
    final words = text.text.trim();
    if (words.isNotEmpty) {
      for (final room in picked) {
        final why = chat.problem(room, words);
        if (why == null) continue;
        locator<ToastService>().show(picked.length == 1 ? why : '${titleOf(room)}: $why', kind: OcToastKind.bad);
        return;
      }
    }
    _sent = true;
    final to = List.of(picked), l = link;
    // (it shows in the chat at once, with its clock: nobody waits here for an upload)
    unawaited(_share.send(shared, to, words, items!, preview: l != null && OcLinks.holds(words, l.url) ? l : null));
    final nav = locator<NavigationService>();
    if (to.length == 1) {
      await nav.replaceWithConversationView(roomId: to.single);
    } else {
      nav.back();
    }
  }

  @override
  void dispose() {
    _gone = true;
    _watch.stop();
    if (!_sent) unawaited(_share.done(shared));   // (left without sending: the phone's copies go)
    text.dispose();
    super.dispose();
  }
}
