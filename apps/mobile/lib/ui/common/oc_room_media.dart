import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../app/app.locator.dart';
import '../../app/app.router.dart';
import '../../models/chat_room.dart';
import '../../models/gif.dart';
import '../../models/oc_error.dart';
import '../../services/api/generated/api_models.g.dart';
import '../../services/api_service.dart';
import '../../services/chat_service.dart';
import '../../services/expiry_service.dart';
import '../../services/media_service.dart';
import '../../services/message_files_service.dart';
import '../../services/transfer_service.dart';
import '../../utils/format.dart';
import '../widgets/common/oc_moving.dart';
import 'oc_form_model.dart';
import 'oc_gallery.dart';
import 'oc_media_spots.dart';

/// The photos, videos and files of one chat, for the pages that show them (the chat, a person's page): which ones are on
/// this phone, downloading the others, and the viewer that slides through them all.
mixin OcRoomMedia on ReactiveViewModel, OcTexts {
  ChatService get chat;
  String get roomId;

  /// a problem, said on the page
  void say(String text);

  bool mine(ApiMessage m) => m.by != null && m.by == chat.uid;

  String author(ApiMessage m) => chat.nameOf(m.by);

  String time(ApiMessage m) => OcFormat.timeMs(chat.timeOf(m));

  String fileUrl(String url) => locator<ApiService>().fileUrl(url);

  // ---- their files: shown from this phone only, downloaded first (MessageFilesService, J11) ----
  final files = locator<MessageFilesService>();

  /// this phone has it (mine still going too)
  bool here(ApiMessage m) => m.id.startsWith('local-') || chat.ownPhoto(m) != null || files.at(m) != null;

  /// [m] is on the screen: where its file is (`file:`), asked for when its kind downloads by itself; null: not here
  String? shown(ApiMessage m) {
    files.want(m, mine: mine(m));
    return files.at(m);
  }

  /// not here and not on its way: a button downloads it
  bool waits(ApiMessage m) => files.known && MessageFilesService.has(m) && !here(m) && !files.coming(m);

  /// how big it is, next to that button
  String waitsText(ApiMessage m) {
    final size = m.image?.size ?? m.video?.size ?? m.doc?.size ?? m.voice?.size;
    return size == null ? t('app.data.tapToLoad') : OcFormat.size(size);
  }

  /// A tap: download it now. Where it is then; null: stopped, or it couldn't be had (said on the page).
  Future<String?> download(ApiMessage m) async {
    try {
      return await files.bring(m);
    } catch (_) {
      if (!disposed) say(t('media.err.download'));
      return null;
    }
  }

  // ---- files on their way: the ring on a photo, a video, a document, a voice message ----
  final _transfers = locator<TransferService>();

  /// The file of [m]: mine going (stop it, or try again when it was refused), or one coming. Null: nothing to say about it.
  OcMoving? moving(ApiMessage m) {
    final state = chat.stateOf(m), id = m.clientId;
    if (state != null && id != null) {
      final failed = state == OcSendState.failed;
      return OcMoving(
        on: _transfers.of(id),
        // (one of several photos: "2 of 4 · 1.2 MB of 3.4 MB")
        text: switch (chat.albumPlace(m)) {
          (final at, final of) => (now) => '${t('up.of', {'a': at, 'b': of})} · ${transferText(now)}',
          null => transferText,
        },
        waiting: !failed,
        onStop: failed ? null : () => chat.discard(m),
        stopLabel: t('up.stop'),
        onRetry: failed ? () => unawaited(retry(m, 'retry')) : null,
        retryLabel: t('mp.retry'),
      );
    }
    return OcMoving(on: _transfers.of(m.id), text: transferText, onStop: () => _transfers.stop(m.id), stopLabel: t('up.stop'));
  }

  /// a photo, a video or a GIF in this chat that the viewer can show
  bool canView(ApiMessage m) {
    if (m.locked != null || m.expired != null || m.once != null || chat.hidden(roomId, m) || chat.hidesAuthor(roomId, m.by)) return false;
    if (m.image case final i?) return i.url.isNotEmpty || i.thumb != null;
    return m.video != null ? m.video!.url.isNotEmpty : OcGif.of(m) != null;
  }

  /// what a picture is called in [spots]: the same before and after it is sent
  static String spotOf(ApiMessage m) => m.clientId ?? m.id;
  final spots = OcMediaSpots();
  late final OcGallery gallery = OcRoomGallery(this);

  /// The viewer is at this message: the page behind goes there ([follow] of each page).
  @mustCallSuper
  void follow(String id) {
    rebuildUi();
  }

  ApiMessage? messageAt(String id) => chat.messages(roomId).where((m) => spotOf(m) == id).firstOrNull;

  /// "Today, 14:20"
  String when(ApiMessage m) => '${OcFormat.day(DateTime.fromMillisecondsSinceEpoch(chat.timeOf(m)), DateTime.now(), today: t('time.today'), yesterday: t('time.yesterday'))}, ${time(m)}';

  Future<void> openMedia(ApiMessage m) async {
    if (!canView(m)) return;
    await locator<NavigationService>().navigateToMediaViewerView(gallery: gallery, start: spotOf(m));
  }

  // ---- a video that is on the phone (mine, or one I opened) shows a sharp picture of itself, not the tiny one of the message ----
  final _frames = <String, String?>{};

  /// its address; null: not here (yet)
  String? videoFrame(ApiMessage m) {
    if (_frames.containsKey(m.id)) return _frames[m.id];
    // (one on its way shows the frame it was picked with)
    if (m.id.startsWith('local-') || files.at(m) == null) return null;
    _frames[m.id] = null;
    unawaited(_makeFrame(m));
    return null;
  }

  Future<void> _makeFrame(ApiMessage m) async {
    try {
      // (kept with the opened files: erased with its message)
      final frame = await ExpiryService.copyOf(m.id, 'frame.jpg');
      if (!frame.existsSync()) {
        final at = files.at(m);
        final bytes = at == null ? null : await locator<MediaService>().frameOf(File.fromUri(Uri.parse(at)).path);
        if (bytes == null) return;
        await ExpiryService.keepCopy(m.id, 'frame.jpg', bytes);
      }
      _frames[m.id] = frame.uri.toString();
      if (!disposed) rebuildUi();
    } catch (_) {
      // (its small picture stays)
    }
  }

  Future<void> retry(ApiMessage m, String? picked) async {
    if (picked == 'discard') return chat.discard(m);
    if (picked != 'retry') return;
    try {
      await chat.retry(m);
    } on OcError catch (e) {
      say(e.message ?? t('chat.sendFailed'));
    }
  }
}

/// All the photos, videos and GIFs of one conversation, for the viewer: the older ones come as it goes back, and the list behind goes
/// along, so that closing goes back to the message of the one on screen.
class OcRoomGallery extends OcGallery {
  OcRoomGallery(this.m) {
    m.addListener(notifyListeners);
  }

  final OcRoomMedia m;
  bool _loading = false;

  List<ApiMessage> get _messages => [for (final x in m.chat.messages(m.roomId).reversed) if (m.canView(x)) x];
  ApiMessage? _of(OcShot s) => _messages.where((x) => OcRoomMedia.spotOf(x) == s.id).firstOrNull;

  @override
  OcMediaSpots get spots => m.spots;

  @override
  List<OcShot> get shots => [for (final x in _messages) _shot(x)];

  OcShot _shot(ApiMessage x) {
    final i = x.image, v = x.video, gif = i == null && v == null ? OcGif.of(x) : null, own = i == null ? null : m.chat.ownPhoto(x), size = v?.size;
    return OcShot(
      id: OcRoomMedia.spotOf(x),
      video: v != null,
      url: v != null ? null : m.files.at(x),
      thumb: own ?? i?.thumb ?? v?.thumb,
      frame: v == null ? null : m.videoFrame(x),
      sharp: own != null || (i != null && i.url.isEmpty),
      width: i?.w ?? v?.w ?? gif!.w,
      height: i?.h ?? v?.h ?? gif!.h,
      length: v == null ? null : [OcFormat.duration(v.dur), if (size != null) OcFormat.size(size)].join(' · '),
      title: m.mine(x) ? m.t('chat.you') : m.author(x),
      subtitle: m.when(x),
      caption: gif != null ? null : x.text,   // (its text is only for apps that don't know GIFs)
      canSave: gif == null && x.nosave != true && (i?.url ?? v!.url).isNotEmpty,
    );
  }

  @override
  bool get more => m.chat.hasOlder(m.roomId);

  /// older messages until there is another photo or video among them (a few pages at a time)
  @override
  Future<void> older() async {
    if (_loading) return;
    _loading = true;
    final had = _messages.length;
    try {
      for (var page = 0; page < 8 && _messages.length == had; page++) {
        if (!await m.chat.loadOlder(m.roomId)) break;
      }
    } catch (_) {
      // (offline: those on the phone)
    } finally {
      _loading = false;
    }
  }

  @override
  void show(String id) => m.follow(id);

  @override
  Future<String?> bring(OcShot s) async {
    final x = _of(s);
    if (x == null) return null;
    // (a player goes by the ending of a file)
    return s.video ? m.files.open(x) : m.files.bring(x);
  }

  @override
  OcMoving? moving(OcShot s) {
    final x = _of(s);
    return x == null ? null : m.moving(x);
  }

  @override
  String get closeLabel => m.t('md.close');
  @override
  String get saveLabel => m.t('app.saveToPhone');
  @override
  String get savedLabel => m.t('app.savedToPhone');
  @override
  String get saveFailedLabel => m.t('up.saveFailed');
  @override
  String get playLabel => m.t('up.play');
  @override
  String get pauseLabel => m.t('voice.pause');
  @override
  String get failedLabel => m.t('media.err.download');

  @override
  void dispose() {
    m.removeListener(notifyListeners);
    super.dispose();
  }
}
