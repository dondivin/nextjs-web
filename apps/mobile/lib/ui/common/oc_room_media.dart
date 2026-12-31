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
import '../../services/api/oc_watch.dart';
import '../../services/api/generated/api_models.g.dart';
import '../../services/api_service.dart';
import '../../services/chat_service.dart';
import '../../services/data_service.dart';
import '../../services/e2ee/oc_sealed.dart';
import '../../services/e2ee_service.dart';
import '../../services/expiry_service.dart';
import '../../services/media_service.dart';
import '../../services/transfer_service.dart';
import '../../utils/format.dart';
import '../widgets/common/oc_moving.dart';
import 'oc_form_model.dart';
import 'oc_gallery.dart';
import 'oc_media_spots.dart';

/// The photos, videos and files of one chat, for the pages that show them (the chat, a person's page): which ones load by
/// themselves, bringing an encrypted one or a video to the phone, and the viewer that slides through them all.
mixin OcRoomMedia on ReactiveViewModel, OcTexts {
  ChatService get chat;
  String get roomId;

  /// a problem, said on the page
  void say(String text);

  final _e2ee = locator<E2eeService>();
  bool mine(ApiMessage m) => m.by != null && m.by == chat.uid;

  String author(ApiMessage m) => chat.nameOf(m.by);

  String time(ApiMessage m) => OcFormat.timeMs(chat.timeOf(m));

  String fileUrl(String url) => locator<ApiService>().fileUrl(url);

  // ---- J11 photos load by themselves, or on a tap (on mobile data / never) ----
  final _data = locator<DataService>();
  final _loaded = <String>{};
  /// (one removed to free space waits for a tap, mine too)
  bool photoLoads(ApiMessage m) => _loaded.contains(m.id) || (!_e2ee.freed(m.image?.url ?? '') && (_data.autoLoadPhotos || mine(m)));

  /// encrypted photos being downloaded, and the ones whose download failed (a tap tries again)
  final _fetchingPhoto = <String>{}, _failedPhoto = <String>{};
  /// the photo is on screen in full (not a preview waiting for a tap or a download)
  bool photoReady(ApiMessage m) => photoLoads(m) && !m.image!.url.startsWith('sealed:');

  /// The photo's address. An encrypted one not on the phone yet (`sealed:`) starts downloading here when photos load
  /// by themselves (or after a tap); it shows once it is decrypted.
  String photoUrl(ApiMessage m) {
    final u = m.image!.url;
    if (!u.startsWith('sealed:')) return fileUrl(u);
    if (photoLoads(m) && !_fetchingPhoto.contains(m.id) && !_failedPhoto.contains(m.id)) {
      _fetchingPhoto.add(m.id);
      // (asked while the bubble is drawn: it starts right after)
      scheduleMicrotask(() => unawaited(_openPhoto(m, u)));
    }
    return u;
  }

  Future<void> _openPhoto(ApiMessage m, String sealed) async {
    String? at;
    var stopped = false;
    final watch = _transfers.begin(m.id, step: OcStep.moving);
    try {
      at = await _e2ee.openSealed(sealed, watch: watch);
    } on OcStopped {
      stopped = true;
    } catch (_) {
      at = null;
    } finally {
      _transfers.end(m.id, watch);
    }
    _fetchingPhoto.remove(m.id);
    if (at == null) {
      _failedPhoto.add(m.id);
      if (!stopped && _loaded.contains(m.id)) say(t('media.err.download'));
    }
    rebuildUi();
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
    // (seen in the viewer: its bubble shows it too)
    if (messageAt(id) case final m? when m.image != null || m.gif != null) _loaded.add(m.id);
    rebuildUi();
  }

  ApiMessage? messageAt(String id) => chat.messages(roomId).where((m) => spotOf(m) == id).firstOrNull;

  /// an encrypted photo for the viewer: the message has its address once it is here
  Future<void> bringPhoto(ApiMessage m) async {
    _loaded.add(m.id);
    if (!m.image!.url.startsWith('sealed:') || !_fetchingPhoto.add(m.id)) return;
    _failedPhoto.remove(m.id);
    await _openPhoto(m, m.image!.url);
  }

  bool photoFailed(ApiMessage m) => _failedPhoto.contains(m.id);

  /// "Today, 14:20"
  String when(ApiMessage m) => '${OcFormat.day(DateTime.fromMillisecondsSinceEpoch(chat.timeOf(m)), DateTime.now(), today: t('time.today'), yesterday: t('time.yesterday'))}, ${time(m)}';

  Future<void> openMedia(ApiMessage m) async {
    if (!canView(m)) return;
    await locator<NavigationService>().navigateToMediaViewerView(gallery: gallery, start: spotOf(m));
  }

  /// "↓ 1.2 MB" on a photo waiting for a tap or its download
  String photoPill(ApiMessage m) => m.image!.size == null ? t('app.data.tapToLoad') : OcFormat.size(m.image!.size!);

  /// a tap on a photo waiting: load it (again, after a failed download)
  void loadPhoto(ApiMessage m) {
    _loaded.add(m.id);
    _failedPhoto.remove(m.id);
    rebuildUi();
  }

  /// a GIF waits for a tap on mobile data, as photos do (the same setting); mine is on its way from here anyway
  bool gifLoads(ApiMessage m) => _loaded.contains(m.id) || _data.autoLoadPhotos || mine(m);

  // ---- opening a video or a document: it is brought to the phone (checked), then shown ----
  final _bringing = <String, Future<String?>>{};

  /// The file of a video or a document, on the phone under its real name (the viewers need the extension); null when I stopped
  /// it. Throws when it can't be had. Asked twice: the same answer.
  Future<String?> bring(ApiMessage m) => _bringing[m.id] ??= _bring(m).whenComplete(() {
        _bringing.remove(m.id);   // (not returned: it would wait for itself)
        if (m.video != null && _frames[m.id] == null) _frames.remove(m.id);   // (it is here now)
      });

  Future<String?> _bring(ApiMessage m) async {
    final v = m.video, d = m.doc;
    var u = v?.url ?? d?.url ?? '';
    if (u.isEmpty) return null; // (still sending)
    final name = v != null ? 'video.mp4' : d!.name;
    final out = await ExpiryService.copyOf(m.id, name);
    if (out.existsSync()) return out.path;
    final watch = _transfers.begin(m.id, step: OcStep.moving);
    try {
      if (u.startsWith('sealed:')) {
        u = await _e2ee.openSealed(u, watch: watch) ?? '';
        if (u.isEmpty) throw const FormatException('not here');
      }
      if (u.startsWith('file:')) {
        await out.parent.create(recursive: true);
        await File.fromUri(Uri.parse(u)).copy(out.path);
      } else {
        await ExpiryService.keepCopy(m.id, name, await OcFileCrypto.openAway(await locator<ApiService>().download(fileUrl(u), watch: watch), sha: v?.sha256 ?? d?.sha256));
      }
      return out.path;
    } on OcStopped {
      return null;
    } finally {
      _transfers.end(m.id, watch);
    }
  }

  bool isBringing(ApiMessage m) => _bringing.containsKey(m.id);

  // ---- a video that is on the phone (mine, or one I opened) shows a sharp picture of itself, not the tiny one of the message ----
  final _frames = <String, String?>{};

  /// its address; null: not here (yet)
  String? videoFrame(ApiMessage m) {
    if (_frames.containsKey(m.id)) return _frames[m.id];
    _frames[m.id] = null;
    if (!m.id.startsWith('local-')) unawaited(_makeFrame(m));   // (one on its way shows the frame it was picked with)
    return null;
  }

  Future<void> _makeFrame(ApiMessage m) async {
    try {
      // (kept with the opened files: erased with its message)
      final frame = await ExpiryService.copyOf(m.id, 'frame.jpg');
      if (!frame.existsSync()) {
        final u = m.video!.url, copy = await ExpiryService.copyOf(m.id, 'video.mp4');
        final from = copy.existsSync() ? copy : (u.startsWith('file:') ? File.fromUri(Uri.parse(u)) : null);
        if (from == null || !from.existsSync()) return;
        final bytes = await locator<MediaService>().frameOf(from.path);
        if (bytes == null) return;
        await frame.parent.create(recursive: true);
        await frame.writeAsBytes(bytes, flush: true);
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
      url: gif != null ? gif.url : i == null || i.url.isEmpty || i.url.startsWith('sealed:') ? null : m.fileUrl(i.url),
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
    if (s.video) return m.bring(x);
    await m.bringPhoto(x);
    if (m.photoFailed(x)) throw const FormatException('not here');
    final now = _of(s)?.image?.url ?? '';
    return now.isEmpty || now.startsWith('sealed:') ? null : m.fileUrl(now);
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
