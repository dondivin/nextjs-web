import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../models/oc_error.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api/oc_watch.dart';
import 'api_service.dart';
import 'transfer_service.dart';
import 'chat_service.dart';
import 'db/oc_repositories.dart';
import 'e2ee/oc_sealed.dart';
import 'e2ee_service.dart';
import 'live_service.dart';
import 'logger_service.dart';

/// What a new story is made of (the post screen fills it).
class OcStoryDraft {
  const OcStoryDraft.text({required this.text, required this.gradient, this.font})
      : kind = ApiMessageStoryKind.text,
        file = null,
        thumb = null,
        overlay = null,
        seconds = null;

  /// [file]: the photo with what was drawn, written and stuck on it already painted in
  const OcStoryDraft.photo({required OcUpload this.file, this.text = ''})
      : kind = ApiMessageStoryKind.photo,
        thumb = null,
        gradient = null,
        font = null,
        overlay = null,
        seconds = null;

  /// [overlay]: what was drawn, written and stuck on it (a transparent PNG of the video's shape)
  const OcStoryDraft.video({required OcUpload this.file, required OcUpload this.thumb, required double this.seconds, this.text = '', this.overlay})
      : kind = ApiMessageStoryKind.video,
        gradient = null,
        font = null;

  final ApiMessageStoryKind kind;
  final OcUpload? file, thumb, overlay;
  final String text;
  final String? gradient;

  /// text stories: sans, condensed or plex (OcType.storyFonts)
  final String? font;
  final double? seconds;
}

/// Who sees a new story and for how long.
class OcStoryOptions {
  const OcStoryOptions({this.audience = ApiStoryItemAudience.contacts, this.people = const [], this.hours = 24, this.replies = true});
  final ApiStoryItemAudience audience;

  /// chosen (selected) or left out (except)
  final List<String> people;
  final int hours;
  final bool replies;
}

/// Stories (API §8.13), database first like the chats: the feed kept on the phone shows at once (also offline), the
/// server's answer replaces it quietly, and the `stories` event asks again. What I watch or react to shows at once and
/// is sent behind (sent again later when the phone was offline).
///
/// End-to-end encrypted stories: a story for anything but "everyone" is encrypted on this phone (photo / video, its
/// small picture, what was drawn on a video, and the text and colours) with new random keys; the server keeps only
/// the encrypted files, and this phone sends the keys to each viewer itself, sealed for them (E2eeService). A
/// viewer's phone keeps the keys, downloads the files, checks and decrypts them, and shows the story from its own copy.
class StoryService with ListenableServiceMixin {
  StoryService() {
    listenToReactiveValues([_version]);
  }

  final _version = ReactiveValue<int>(0);
  int get version => _version.value;
  void _changed() => _version.value++;

  KeptAnswerRepository get _kept => KeptAnswerRepository();
  ChatService get _chat => locator<ChatService>();
  OcApi get _api => locator<ApiService>().api;
  final _log = locator<LoggerService>();

  StreamSubscription<ApiStreamEvent>? _sub;
  List<ApiStoryAuthor> _feed = const [];

  /// watched (and reactions) not yet told to the server: story id → reaction ('' = only watched)
  final _unsent = <String, String>{};

  /// a story being sent now (its draft, shown on my ring)
  OcStoryDraft? posting;

  bool _loaded = false;

  /// Start following the stream (once, after sign-in), with the feed kept on the phone first.
  void attach() {
    if (_sub != null) return;
    _sub = locator<LiveService>().events.listen(_onEvent);
    unawaited(_useKept().then((_) => refresh()));
  }

  void _onEvent(ApiStreamEvent e) {
    switch (e) {
      case ApiHelloEvent():
        unawaited(refresh());   // (re)connected: what changed meanwhile
      case ApiStoriesEvent():
        unawaited(refresh());
      case ApiStoryViewEvent():
        unawaited(refresh());   // someone reacted to my story: its count
      default:
    }
  }

  Future<void> _useKept() async {
    try {
      final raw = await _kept.read('stories');
      if (raw != null && !_loaded) {
        final r = ApiStoriesResult.fromJson(jsonDecode(raw) as Map<String, Object?>);
        for (final e in r.profiles.entries) {
          _chat.profiles.putIfAbsent(e.key, () => e.value);
        }
        _feed = r.feed;
        unawaited(_openSealed());
        final u = await _kept.read('storyUnsent');
        if (u != null) _unsent.addAll((jsonDecode(u) as Map).cast<String, String>());
        _changed();
      }
    } catch (e, s) {
      _log.error('stories: the kept feed could not be read', e, s);
    }
  }

  /// Ask the server for the feed (quietly: offline keeps what the phone has).
  Future<void> refresh() async {
    if (_chat.uid == null) return;
    await _sendUnsent();
    try {
      final r = await _api.stories();
      _chat.profiles.addAll(r.profiles);
      _loaded = true;
      _feed = r.feed;
      // what I watched while offline stays watched until the server knows
      for (final id in _unsent.keys) {
        _patch(id, (j) => j['seen'] = true);
      }
      _changed();
      unawaited(_kept.write('stories', jsonEncode(ApiStoriesResult(feed: _feed, profiles: r.profiles).toJson())));
      unawaited(_dropEnded().then((_) => _openSealed()));
    } on OcError catch (e) {
      if (!e.offline) _log.warn('stories: feed not loaded (${e.message})');
    } catch (e, s) {
      _log.error('stories: feed not loaded', e, s);
    }
  }

  void _keep() {
    final profiles = {
      for (final a in _feed) if (_chat.profiles[a.uid] != null) a.uid: _chat.profiles[a.uid]!,
    };
    unawaited(_kept.write('stories', jsonEncode(ApiStoriesResult(feed: _feed, profiles: profiles).toJson())));
  }

  // ---- reading ----
  String? get _me => _chat.uid;

  /// shown stories only: an encrypted one once it is opened on this phone (its keys came and its files are here)
  List<ApiStoryItem> _open(List<ApiStoryItem> items) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return [
      for (final i in items)
        if (i.expiresAt > now)
          if (i.sealed != true) i else if (_opened[i.id] != null) _opened[i.id]!,
    ];
  }

  // ---- encrypted stories ----
  /// opened encrypted stories: the item with its files on the phone (file: addresses) and its text
  final _opened = <String, ApiStoryItem>{};
  final _opening = <String>{};

  static String _keyName(String id) => 'storyKeys:$id';

  /// The keys of an encrypted story arrived (E2eeService opened the box): kept, then the story is opened.
  Future<void> keepKeys(String id, String keys) async {
    await _kept.write(_keyName(id), keys);
    unawaited(_openSealed());
  }

  /// the keys kept here of the encrypted stories shown now, for a new device of mine (DevicesService)
  Future<Map<String, String>> keysHere() async => {
        for (final a in _feed)
          for (final i in a.items)
            if (i.sealed == true) i.id: ?await _kept.read(_keyName(i.id)),
      };

  /// open every encrypted story of the feed whose keys are here (one at a time; quietly retried after the next feed)
  Future<void> _openSealed() async {
    for (final a in [..._feed]) {
      for (final i in a.items) {
        if (i.sealed != true || _opened.containsKey(i.id) || !_opening.add(i.id)) continue;
        try {
          final o = await _openOne(i);
          if (o != null) {
            _opened[i.id] = o;
            _changed();
          }
        } catch (e) {
          _log.warn('stories: encrypted story ${i.id} not opened', e);
        } finally {
          _opening.remove(i.id);
        }
      }
    }
  }

  Future<ApiStoryItem?> _openOne(ApiStoryItem i) async {
    final raw = await _kept.read(_keyName(i.id));
    if (raw == null) return null;   // (its keys haven't come: this phone can't open it)
    final k = (jsonDecode(raw) as Map).cast<String, Object?>();
    var inside = const <String, Object?>{};
    final c = i.cipher, ck = k['c'] as String?;
    if (c != null && ck != null) inside = (jsonDecode(utf8.decode(OcFileCrypto.decrypt(base64Decode(c.b), ck))) as Map).cast<String, Object?>();
    final api = locator<ApiService>();
    Future<String?> file(String? url, String? sha, String? key, String part) async {
      if (url == null || key == null) return null;
      final f = await _localFile(i.id, part);
      if (!await f.exists()) {
        await f.writeAsBytes(await OcFileCrypto.openAway(await api.download(api.fileUrl(url)), key: key, sha: sha), flush: true);
      }
      return f.uri.toString();
    }

    return ApiStoryItem.fromJson({
      ...i.toJson(),
      'url': await file(i.file?.url, i.file?.sha256, k['f'] as String?, i.kind == ApiMessageStoryKind.video ? 'f.mp4' : 'f.img'),
      'thumb': await file(i.thumbFile?.url, i.thumbFile?.sha256, k['t'] as String?, 't.img'),
      'overlay': await file(i.overlayFile?.url, i.overlayFile?.sha256, k['o'] as String?, 'o.png'),
      'text': inside['text'] ?? '',
      'gradient': inside['gradient'],
      'font': inside['font'],
    });
  }

  // ---- their files: shown from this phone only ----
  /// the file of a story on its way, in TransferService
  static String fileKey(String id) => 'story:$id';

  final _coming = <String, Future<({String? url, String? thumb, String? overlay})>>{};

  /// The files of [i] on this phone (`file:`), downloaded first when they aren't here (an encrypted one has them already, [_openOne]);
  /// kept until it ends. Throws when it can't be had.
  Future<({String? url, String? thumb, String? overlay})> bring(ApiStoryItem i) => _coming[i.id] ??= _bring(i).whenComplete(() {
        _coming.remove(i.id);   // (not returned: it would wait for itself)
      });

  Future<({String? url, String? thumb, String? overlay})> _bring(ApiStoryItem i) async {
    final api = locator<ApiService>(), transfers = locator<TransferService>();
    Future<String?> file(String? url, String part, [OcWatch? watch]) async {
      if (url == null || url.isEmpty || url.startsWith('file:')) return url == '' ? null : url;
      final f = await _localFile(i.id, part);
      if (!await f.exists()) {
        final half = await File('${f.path}.half').writeAsBytes(await api.download(api.fileUrl(url), watch: watch), flush: true);
        await half.rename(f.path);
      }
      return f.uri.toString();
    }

    // (small ones, and the story is there without them)
    Future<String?> small(String? url, String part) => file(url, part).catchError((Object e) {
          _log.warn('stories: $part of ${i.id} not loaded', e);
          return null;
        });
    final watch = transfers.begin(fileKey(i.id), step: OcStep.moving);
    try {
      final (url, thumb, overlay) = await (
        file(i.url, i.kind == ApiMessageStoryKind.video ? 'f.mp4' : 'f.img', watch),
        small(i.thumb, 't.img'),
        small(i.overlay, 'o.png'),
      ).wait;
      return (url: url, thumb: thumb, overlay: overlay);
    } finally {
      transfers.end(fileKey(i.id), watch);
    }
  }

  /// where a story's part is kept on the phone (removed when the story ends)
  Future<File> _localFile(String id, String part) async {
    final dir = Directory('${(await E2eeService.mediaDir()).path}/stories');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/$id-$part');
  }

  /// the files of stories that ended go
  Future<void> _dropEnded() async {
    final live = {for (final a in _feed) for (final i in a.items) i.id};
    _opened.removeWhere((id, _) => !live.contains(id));
    try {
      final dir = Directory('${(await E2eeService.mediaDir()).path}/stories');
      if (!await dir.exists()) return;
      await for (final f in dir.list()) {
        final name = f.uri.pathSegments.last, id = name.split('-').first;
        if (!live.contains(id)) await f.delete();
      }
    } catch (e) {
      _log.warn('stories: old files not removed', e);
    }
  }

  /// Encrypt a new story: the files (each with its own key) and what it says; the keys go to the viewers later.
  Future<({OcUpload? file, OcUpload? thumb, OcUpload? overlay, String cipher, String? sha, String? thumbSha, String? overlaySha, String keys, Map<String, List<int>> plain})> _seal(OcStoryDraft d) async {
    final keys = <String, String>{}, shas = <String, String>{}, plain = <String, List<int>>{};
    Future<OcUpload?> up(OcUpload? u, String k, String part) async {
      if (u == null) return null;
      final e = await OcFileCrypto.encryptAway(u.bytes);
      keys[k] = e.key;
      shas[k] = e.sha;
      plain[part] = u.bytes;
      return OcUpload(bytes: e.data, filename: 'story.bin', contentType: 'application/octet-stream');
    }

    final file = await up(d.file, 'f', d.kind == ApiMessageStoryKind.video ? 'f.mp4' : 'f.img');
    final thumb = await up(d.thumb, 't', 't.img');
    final overlay = await up(d.overlay, 'o', 'o.png');
    final words = OcFileCrypto.encrypt(utf8.encode(jsonEncode({
      if (d.text.trim().isNotEmpty) 'text': d.text.trim(),
      'gradient': ?d.gradient,
      'font': ?d.font,
    })));
    keys['c'] = words.key;
    return (
      file: file,
      thumb: thumb,
      overlay: overlay,
      cipher: jsonEncode({'v': 1, 'b': base64Encode(words.data)}),
      sha: shas['f'],
      thumbSha: shas['t'],
      overlaySha: shas['o'],
      keys: jsonEncode(keys),
      plain: plain,
    );
  }

  /// my running stories, oldest first
  List<ApiStoryItem> get mine => _open(_feed.where((a) => a.uid == _me).firstOrNull?.items ?? const []);

  /// other people with stories: unseen first, then seen, muted last (the server's order inside each)
  List<ApiStoryAuthor> get others {
    final list = [
      for (final a in _feed)
        if (a.uid != _me && _open(a.items).isNotEmpty) a,
    ];
    int rank(ApiStoryAuthor a) => a.muted == true ? 2 : (unseen(a.uid) ? 0 : 1);
    final ranked = [for (var i = 0; i < list.length; i++) (i, list[i])]..sort((x, y) {
        final r = rank(x.$2).compareTo(rank(y.$2));
        return r != 0 ? r : x.$1.compareTo(y.$1);
      });
    return [for (final x in ranked) x.$2];
  }

  /// a person's running stories, oldest first
  List<ApiStoryItem> of(String uid) => uid == _me ? mine : _open(_feed.where((a) => a.uid == uid).firstOrNull?.items ?? const []);

  /// has stories I haven't watched (muted people never show "new")
  bool unseen(String uid) {
    final a = _feed.where((x) => x.uid == uid).firstOrNull;
    if (a == null || a.muted == true) return false;
    return _open(a.items).any((i) => !i.seen && !_unsent.containsKey(i.id));
  }

  /// the ring on a person's picture: null no story, true new, false all seen
  bool? ringOf(String uid) => of(uid).isEmpty ? null : (uid == _me ? false : unseen(uid));

  bool muted(String uid) => _feed.where((x) => x.uid == uid).firstOrNull?.muted == true;

  /// the first story to open for a person (the first not yet watched)
  int startOf(String uid) {
    final items = of(uid);
    final i = items.indexWhere((x) => !x.seen && !_unsent.containsKey(x.id));
    return i < 0 ? 0 : i;
  }

  // ---- watching ----
  /// I watched [id] (shown at once, told to the server behind)
  void watched(String id) {
    final item = _find(id);
    if (item == null || item.seen || _unsent.containsKey(id) || _isMine(id)) return;
    _unsent[id] = '';
    _changed();
    unawaited(_sendUnsent());
  }

  /// a quick reaction (an emoji) to someone's story
  void react(String id, String emoji) {
    _unsent[id] = emoji;
    _patch(id, (j) => j['reaction'] = emoji);
    _changed();
    unawaited(_sendUnsent());
  }

  Future<void> _sendUnsent() async {
    if (_unsent.isEmpty) return;
    for (final e in Map.of(_unsent).entries) {
      try {
        await _api.storyView(ApiStoryViewInput(id: e.key, reaction: e.value.isEmpty ? null : e.value));
        _unsent.remove(e.key);
        _patch(e.key, (j) => j['seen'] = true);
      } on OcError catch (err) {
        if (err.offline) break;   // later
        _unsent.remove(e.key);   // gone / not allowed: nothing more to tell
      } catch (_) {
        break;
      }
    }
    unawaited(_kept.write('storyUnsent', _unsent.isEmpty ? null : jsonEncode(_unsent)));
    _keep();
  }

  /// answer a story: a message in our private chat
  Future<void> reply(String id, String text) async {
    await _api.storyReply(ApiStoryReplyInput(id: id, text: text, clientId: 'sr-${DateTime.now().microsecondsSinceEpoch}'));
  }

  // ---- my stories ----
  /// the story being sent, in TransferService
  static const postingKey = 'story';

  /// post a story (my ring shows it as being sent meanwhile); throws OcError when the server refuses it
  Future<void> post(OcStoryDraft d, OcStoryOptions o) async {
    posting = d;
    _changed();
    final transfers = locator<TransferService>(), watch = transfers.begin(postingKey);
    try {
      // for my contacts or chosen people: encrypted end to end (a story for everyone stays open, like a channel)
      final e2ee = locator<E2eeService>();
      if (o.audience != ApiStoryItemAudience.everyone && e2ee.on) {
        final s = await _seal(d);
        final r = await _api.storyPost(
          kind: d.kind.wire,
          file: s.file == null ? null : OcWatchedUpload(s.file!, watch),
          thumb: s.thumb,
          overlay: s.overlay,
          sealed: 'true',
          cipher: s.cipher,
          sha256: s.sha,
          thumbSha256: s.thumbSha,
          overlaySha256: s.overlaySha,
          duration: d.seconds == null ? null : '${d.seconds!.ceil()}',
          audience: o.audience.wire,
          people: o.people.isEmpty ? null : jsonEncode(o.people),
          hours: '${o.hours}',
          replies: '${o.replies}',
          opId: 'sp-${DateTime.now().microsecondsSinceEpoch}',
        );
        // my own copy: kept as it is (nothing to download), and its keys for this phone
        for (final e in s.plain.entries) {
          await (await _localFile(r.id, e.key)).writeAsBytes(e.value, flush: true);
        }
        await _kept.write(_keyName(r.id), s.keys);
        await e2ee.sendStoryKeys(r.id, r.viewers ?? const [], s.keys);
      } else {
        await _api.storyPost(
          kind: d.kind.wire,
          file: d.file == null ? null : OcWatchedUpload(d.file!, watch),
          thumb: d.thumb,
          text: d.text.trim().isEmpty ? null : d.text.trim(),
          gradient: d.gradient,
          font: d.font,
          overlay: d.overlay,
          duration: d.seconds == null ? null : '${d.seconds!.ceil()}',
          audience: o.audience.wire,
          people: o.people.isEmpty ? null : jsonEncode(o.people),
          hours: '${o.hours}',
          replies: '${o.replies}',
          opId: 'sp-${DateTime.now().microsecondsSinceEpoch}',
        );
      }
    } finally {
      transfers.end(postingKey, watch);
      posting = null;
      _changed();
    }
    await refresh();
  }

  Future<void> delete(String id) async {
    await _api.storyDelete(ApiStoryDeleteInput(id: id));
    _feed = [
      for (final a in _feed)
        ApiStoryAuthor.fromJson({...a.toJson(), 'items': [for (final i in a.items) if (i.id != id) i.toJson()]}),
    ];
    _changed();
    _keep();
  }

  /// who watched my story (kept: shown at once next time)
  Future<ApiStoryViewersResult?> keptViewers(String id) async {
    final raw = await _kept.read('storyViewers:$id');
    return raw == null ? null : ApiStoryViewersResult.fromJson(jsonDecode(raw) as Map<String, Object?>);
  }

  Future<ApiStoryViewersResult> viewers(String id) async {
    final r = await _api.storyViewers(ApiStoryViewersInput(id: id));
    _chat.profiles.addAll(r.profiles);
    unawaited(_kept.write('storyViewers:$id', jsonEncode(r.toJson())));
    return r;
  }

  // ---- privacy ----
  Future<ApiStorySettingsResult?> keptSettings() async {
    final raw = await _kept.read('storySettings');
    return raw == null ? null : ApiStorySettingsResult.fromJson(jsonDecode(raw) as Map<String, Object?>);
  }

  Future<ApiStorySettingsResult> settings() async {
    final r = await _api.storySettings();
    _chat.profiles.addAll(r.profiles);
    unawaited(_kept.write('storySettings', jsonEncode(r.toJson())));
    return r;
  }

  /// mute / unmute someone's stories
  Future<void> mute(String uid, bool on) async {
    await _api.storyMute(ApiStoryMuteInput(uid: uid, on: on));
    _feed = [for (final a in _feed) a.uid == uid ? ApiStoryAuthor.fromJson({...a.toJson(), 'muted': on}) : a];
    _changed();
    _keep();
  }

  /// hide all my stories from someone (or show them again)
  Future<void> hide(String uid, bool on) => _api.storyHide(ApiStoryHideInput(uid: uid, on: on));

  // ---- helpers ----
  ApiStoryItem? _find(String id) {
    for (final a in _feed) {
      for (final i in a.items) {
        if (i.id == id) return i;
      }
    }
    return null;
  }

  bool _isMine(String id) => mine.any((i) => i.id == id);

  /// change one story in the feed (its JSON)
  void _patch(String id, void Function(Map<String, Object?> j) change) {
    _feed = [
      for (final a in _feed)
        a.items.any((i) => i.id == id)
            ? ApiStoryAuthor.fromJson({
                ...a.toJson(),
                'items': [
                  for (final i in a.items)
                    if (i.id == id) (Map<String, Object?>.of(i.toJson())..let(change)) else i.toJson(),
                ],
              })
            : a,
    ];
  }

  /// signed out: forget it all (the phone's copy goes with the database)
  void reset() {
    _feed = const [];
    _unsent.clear();
    _loaded = false;
    posting = null;
    _changed();
  }
}

extension on Map<String, Object?> {
  void let(void Function(Map<String, Object?>) f) => f(this);
}
