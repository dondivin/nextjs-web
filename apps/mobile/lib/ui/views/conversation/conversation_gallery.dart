import '../../../models/gif.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../utils/format.dart';
import '../../common/oc_gallery.dart';
import '../../common/oc_media_spots.dart';
import '../../widgets/common/oc_moving.dart';
import 'conversation_viewmodel.dart';

/// All the photos, videos and GIFs of one conversation, for the viewer: the older ones come as it goes back, and the list behind goes
/// along, so that closing goes back to the message of the one on screen.
class ConversationGallery extends OcGallery {
  ConversationGallery(this.m) {
    m.addListener(notifyListeners);
  }

  final ConversationViewModel m;
  bool _loading = false;

  List<ApiMessage> get _messages => [for (final x in m.chat.messages(m.roomId).reversed) if (m.canView(x)) x];
  ApiMessage? _of(OcShot s) => _messages.where((x) => ConversationViewModel.spotOf(x) == s.id).firstOrNull;

  @override
  OcMediaSpots get spots => m.spots;

  @override
  List<OcShot> get shots => [for (final x in _messages) _shot(x)];

  OcShot _shot(ApiMessage x) {
    final i = x.image, v = x.video, gif = i == null && v == null ? OcGif.of(x) : null, own = i == null ? null : m.chat.ownPhoto(x), size = v?.size;
    return OcShot(
      id: ConversationViewModel.spotOf(x),
      video: v != null,
      url: gif != null ? gif.url : i == null || i.url.isEmpty || i.url.startsWith('sealed:') ? null : m.fileUrl(i.url),
      thumb: own ?? i?.thumb ?? v?.thumb,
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
  String get failedLabel => m.t('media.err.download');

  @override
  void dispose() {
    m.removeListener(notifyListeners);
    super.dispose();
  }
}
