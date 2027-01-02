import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:uuid/uuid.dart';

import '../app/app.locator.dart';
import '../models/oc_error.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api/oc_watch.dart';
import 'api_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'db/oc_database.dart';
import 'db/oc_repositories.dart';
import 'e2ee_service.dart';
import 'expiry_service.dart';
import 'logger_service.dart';
import 'transfer_service.dart';

/// What the sync engine did, for ChatService to show.
sealed class OcSyncEvent {
  const OcSyncEvent();
}

/// a queued message reached the server: its id there
class OcSent extends OcSyncEvent {
  const OcSent({required this.clientId, required this.room, required this.id, this.item, this.result});
  final String clientId, room, id;
  final OcQueued? item;

  /// a setting: the server's answer (JSON), e.g. the pins and archive as saved
  final Map<String, Object?>? result;
}

/// not sent yet (no network, server busy): it waits and goes by itself
class OcWaiting extends OcSyncEvent {
  const OcWaiting({required this.clientId, required this.error});
  final String clientId;
  final OcError error;
}

/// the server refused it (Retry / Discard)
class OcRefused extends OcSyncEvent {
  const OcRefused({required this.clientId, required this.error, this.item});
  final String clientId;
  final OcError error;

  /// what was refused (a change: to undo it)
  final OcQueued? item;
}

/// I stopped it before it was all there: it is out of the queue
class OcDropped extends OcSyncEvent {
  const OcDropped(this.clientId);
  final String clientId;
}

/// a page of `sync` (already saved on the phone)
class OcPulled extends OcSyncEvent {
  const OcPulled(this.page);
  final ApiSyncResult page;
}

/// The sync engine (docs/CHAT-MOBILE-API.md §8.10): sends the queue first (each with its opId, so a retry never
/// sends twice), then asks `sync` for what changed since the cursor, saving each page and the new cursor in one
/// transaction. [run] at start-up, when the app comes back, when the network returns and after a push; never two at
/// once. Screens don't use it: ChatService does, and follows [events].
class SyncService {
  final _db = locator<OcDatabase>();
  late final _outbox = OutboxRepository(_db);
  late final _messages = MessageRepository(_db);
  late final _profiles = ProfileRepository(_db);
  late final _state = SyncStateRepository(_db);
  late final _hidden = HiddenRepository(_db);
  final _log = locator<LoggerService>();

  final _events = StreamController<OcSyncEvent>.broadcast(sync: true);
  Stream<OcSyncEvent> get events => _events.stream;

  OutboxRepository get outbox => _outbox;
  MessageRepository get messages => _messages;
  ProfileRepository get profiles => _profiles;
  SyncStateRepository get state => _state;
  HiddenRepository get hidden => _hidden;

  /// a new id for one change (8–64 of A-Z a-z 0-9 _ -)
  static String newOpId() => const Uuid().v4();

  /// the clock (tests move it)
  int Function() now = () => DateTime.now().millisecondsSinceEpoch;

  /// sync only while someone is signed in (ChatService sets it)
  bool Function() canRun = () => false;

  Future<void>? _running;
  bool _again = false, _stopped = false;
  Timer? _timer;
  /// what is on its way now, by opId: whoever wants to send it too waits for the same answer
  final _inFlight = <String, Future<OcSyncEvent>>{};

  // ---- the whole run ----
  /// Push the queue, then pull; a call during a run makes one more run after it. Something changed (start-up, back
  /// online, the app came back, a push): everything waiting goes now. [timed]: the retry timer, only what is due.
  Future<void> run({bool timed = false}) {
    if (!timed) _all = true;
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  bool _all = false;

  Future<void> _loop() async {
    do {
      _again = false;
      if (!canRun() || _stopped) return;
      final all = _all;
      _all = false;
      try {
        final offline = !await push(all: all);
        if (!offline) await pull();
      } catch (e, s) {
        _log.error('sync: run stopped', e, s);
      }
    } while (_again);
  }

  /// Stop (signed out): no more runs or retries until [resume].
  void stop() {
    _stopped = true;
    _timer?.cancel();
    _timer = null;
  }

  void resume() => _stopped = false;

  // ---- the send queue ----
  /// Send what waits, oldest first ([all]: also what waits for its next try). False: the network is gone (the
  /// rest waits). Files have a line of their own: a video that takes minutes never holds up what I write meanwhile (each
  /// message has its place by when it was written, whichever arrives first).
  Future<bool> push({bool all = false}) async {
    final due = await _outbox.due(all ? 1 << 53 : now());
    Future<bool> line(bool files) async {
      for (final q in due) {
        if ((q.file != null) != files) continue;
        final e = await _deliver(q);
        if (e is OcWaiting) return !e.error.offline;
      }
      return true;
    }

    final there = await Future.wait([line(false), line(true)]);
    _schedule();
    return there.every((x) => x);
  }

  /// Send one queued message now (its first try, or Retry), after the older ones still waiting, so a chat keeps its
  /// order (files after files, the rest after the rest: see [push]). Already on its way (a run took it): waits for that answer.
  /// Null: not in the queue.
  Future<OcSyncEvent?> deliver(String clientId) async {
    final all = await _outbox.all();
    final at = all.indexWhere((x) => x.clientId == clientId);
    if (at < 0) return null;
    for (final older in all.take(at)) {
      if (older.failed || (older.file != null) != (all[at].file != null)) continue;
      final e = await _deliver(older);
      if (e is OcWaiting) {
        // (the older one waits: this one waits behind it)
        final q = all[at];
        await _outbox.missed(q.opId, failed: false, nextAt: now() + 1000, error: e.error.message ?? '${e.error.status}');
        final w = OcWaiting(clientId: clientId, error: e.error);
        _events.add(w);
        _schedule();
        return w;
      }
    }
    final e = await _deliver(all[at]);
    if (e is OcWaiting) _schedule();
    return e;
  }

  /// what I stopped or threw away: a run may still hold it in its list
  final _dropped = <String>{};

  /// A message of mine that hasn't gone is not to go: its file stops on its way, and it leaves the queue. (Once all of it is
  /// at the server it is sent: nothing can stop it then.)
  Future<void> drop(String clientId) async {
    _dropped.add(clientId);
    locator<TransferService>().stop(clientId);
    await _outbox.remove(clientId);
  }

  Future<OcSyncEvent> _deliver(OcQueued q) => _inFlight[q.opId] ??= _try(q);

  Future<OcSyncEvent> _try(OcQueued q) async {
    OcSyncEvent e;
    final transfers = locator<TransferService>();
    OcWatch? watch;
    try {
      if (_dropped.contains(q.clientId)) throw const OcStopped();
      if (q.file != null) watch = transfers.begin(q.clientId);
      q = await _withLink(q);
      final id = await _call(q, watch);
      await _outbox.remove(q.clientId);
      e = OcSent(clientId: q.clientId, room: q.room, id: id, item: q, result: _results.remove(q.opId));
    } on OcStopped {
      await _outbox.remove(q.clientId);
      e = OcDropped(q.clientId);
    } on OcError catch (err) {
      // (409: someone has another device since it was sealed: sealed again for all of them, and sent)
      final again = err.status == 409 && await _sealAgain(q);
      final wait = again ? Duration.zero : _retryIn(err, q.attempts);
      await _outbox.missed(q.opId, failed: wait == null, nextAt: wait == null ? 0 : now() + wait.inMilliseconds, error: err.message ?? '${err.status}');
      // (a refused change has no Retry: it leaves the queue and is undone)
      if (wait == null && !q.kind.isMessage) await _outbox.remove(q.clientId);
      e = wait == null ? OcRefused(clientId: q.clientId, error: err, item: q) : OcWaiting(clientId: q.clientId, error: err);
    } catch (err) {
      // (not an answer of the server: a bug or a broken row; it would fail again the same way)
      _log.warn('sync: queued message ${q.opId} not sendable', err);
      final failure = OcError(status: -1, message: '$err');
      await _outbox.missed(q.opId, failed: true, nextAt: 0, error: '$err');
      if (!q.kind.isMessage) await _outbox.remove(q.clientId);
      e = OcRefused(clientId: q.clientId, error: failure, item: q);
    } finally {
      if (watch != null) transfers.end(q.clientId, watch);
      unawaited(_inFlight.remove(q.opId));
    }
    _events.add(e);
    return e;
  }

  /// how long a message waits for the preview of its link before it goes without
  static const linkWait = Duration(seconds: 8);

  /// A link sent before its preview was there (pasted and sent at once, or written offline): asked for now, so that it is inside
  /// the message, sealed with it where the chat is encrypted. Who reads it loads nothing.
  Future<OcQueued> _withLink(OcQueued q) async {
    final url = q.payload['link'];
    if (url is! String || q.payload['preview'] != null || q.payload['sealed'] != null) return q;
    ApiMessagePreview? p;
    try {
      p = await locator<ChatService>().linkPreview(url).timeout(linkWait);
    } on OcError catch (e) {
      if (e.offline) return q;   // (the message waits too: asked again with it)
    } on TimeoutException {
      // (a slow page: the link goes on its own)
    }
    if (locator<ChatService>().isUnsafe(url)) throw OcError(status: 400, message: locator<ConfigService>().t('rule.unsafeLink'));   // (refused here: a sealed message can't be read by the server)
    final add = <String, Object?>{'link': null, 'preview': ?p?.toJson()};
    await _outbox.patch(q.opId, add);
    return q.having(add);
  }

  Future<bool> _sealAgain(OcQueued q) async {
    try {
      return await locator<E2eeService>().sealAgain(q);
    } catch (e) {
      _log.warn('sync: queued message ${q.opId} not sealed again', e);
      return false;
    }
  }

  /// how long until the next try; null = refused for good (the person decides)
  Duration? _retryIn(OcError e, int attempts) {
    final s = e.status;
    if (s == 409) return const Duration(seconds: 3);   // chat.err.opBusy: the first try is still running
    if (s == 0 || s == 408 || s == 425 || s >= 500) return Duration(milliseconds: min(2000 * pow(2, min(attempts, 8)).toInt(), 5 * 60 * 1000));
    return null;   // 400 (opId, rules), 401, 403, 404, 413, 429 (slow mode)…
  }

  void _schedule() {
    unawaited(_outbox.nextDue().then((at) {
      _timer?.cancel();
      _timer = null;
      if (at == null || _stopped) return;
      _timer = Timer(Duration(milliseconds: max(0, at - now()) + 50), () => unawaited(run(timed: true)));
    }).catchError((Object e) {
      _log.warn('sync: next try not planned', e);
    }));
  }

  final _results = <String, Map<String, Object?>>{};

  Future<String> _call(OcQueued q, OcWatch? watch) async {
    final api = locator<ApiService>().api;
    if (q.kind == OcOutboxKind.setting) {
      final b = {...q.body, 'opId': q.opId};
      _results[q.opId] = switch (q.call) {
        'chat-prefs' => (await api.chatPrefs(ApiChatPrefsInput.fromJson(b))).toJson(),
        'my-teams' => (await api.myTeams(ApiMyTeamsInput.fromJson(b))).toJson(),
        'chat-folders' => (await api.chatFolders(ApiChatFoldersInput.fromJson(b))).toJson(),
        'pm-policy' => (await api.pmPolicy(ApiPmPolicyInput.fromJson(b))).toJson(),
        'privacy' => (await api.privacy(ApiPrivacyInput.fromJson(b))).toJson(),
        'profile' => (await api.profile(ApiProfileInput.fromJson(b))).toJson(),
        _ => throw StateError('unknown setting ${q.call}'),
      };
      return '';
    }
    final p = q.payload;
    final room = p['room'] as String?, pmTo = p['pmTo'] as String?, dmTo = p['dmTo'] as String?;
    final replyTo = q.replyTo;
    final text = q.text ?? '';
    // when it was written: it may have waited here (the date of a message never changes)
    final sentAt = q.kind.isMessage ? q.local.ts : null;
    // end-to-end encrypted: a private chat whose other side has keys, an encrypted group (E2eeService)
    if (q.kind.isMessage) {
      final e2ee = locator<E2eeService>();
      final sealed = await e2ee.sealQueued(q, watch: watch);
      // (a view-once photo never goes plain: the server would hold it)
      if (sealed == null && p['once'] == true) throw OcError(status: 422, message: locator<ConfigService>().t('once.err.sealed'));
      if (sealed != null) {
        if (_dropped.contains(q.clientId)) throw const OcStopped();
        final id = (await api.send(ApiSendInput(
          text: '',
          room: pmTo == null ? room : null,
          pmTo: pmTo,
          clientId: q.clientId,
          sentAt: sentAt,
          reply: replyTo == null ? null : ApiSendInputReply(id: replyTo),
          cipher: sealed.cipher,
          file: sealed.fileId,
          once: p['once'] == true ? true : null,
          poll: p['poll'] == null ? null : const ApiSendInputPoll(),   // (its answers are sealed)
          opId: q.opId,
        )))
            .id;
        await e2ee.rememberMine(id, sealed);
        return id;
      }
    }
    switch (q.kind) {
      case OcOutboxKind.photo:
        return (await api.image(
          file: _upload(q, watch),
          text: text.isEmpty ? null : text,
          room: room,
          pmTo: pmTo,
          dmTo: dmTo,
          clientId: q.clientId,
          sentAt: '$sentAt',
          reply: replyTo == null ? null : jsonEncode({'id': replyTo}),
          batch: p['batch'] as String?,
          opId: q.opId,
        ))
            .id;
      case OcOutboxKind.voice:
        return (await api.voice(
          file: _upload(q, watch),
          duration: ((p['seconds'] as num?) ?? 0).toStringAsFixed(1),
          peaks: jsonEncode(p['peaks'] ?? const []),
          room: room,
          pmTo: pmTo,
          dmTo: dmTo,
          clientId: q.clientId,
          sentAt: '$sentAt',
          reply: replyTo == null ? null : jsonEncode({'id': replyTo}),
          opId: q.opId,
        ))
            .id;
      case OcOutboxKind.video:
        final thumb = base64Decode((p['thumbB64'] as String?) ?? '');
        return (await api.video(
          file: _upload(q, watch),
          duration: ((p['seconds'] as num?) ?? 0).toStringAsFixed(1),
          width: '${p['w'] ?? 0}',
          height: '${p['h'] ?? 0}',
          thumb: thumb.isEmpty ? null : OcUpload(bytes: thumb, filename: 'thumb.jpg', contentType: 'image/jpeg'),
          text: text.isEmpty ? null : text,
          room: room,
          pmTo: pmTo,
          dmTo: dmTo,
          clientId: q.clientId,
          sentAt: '$sentAt',
          reply: replyTo == null ? null : jsonEncode({'id': replyTo}),
          fwd: p['fwd'] == true ? 'true' : null,
          opId: q.opId,
        ))
            .id;
      case OcOutboxKind.doc:
        return (await api.doc(
          file: _upload(q, watch),
          name: p['name'] as String?,
          text: text.isEmpty ? null : text,
          room: room,
          pmTo: pmTo,
          dmTo: dmTo,
          clientId: q.clientId,
          sentAt: '$sentAt',
          reply: replyTo == null ? null : jsonEncode({'id': replyTo}),
          fwd: p['fwd'] == true ? 'true' : null,
          opId: q.opId,
        ))
            .id;
      case OcOutboxKind.sticker:
        return (await api.stickerSend(ApiStickerSendInput(
          url: p['sticker'] as String,
          room: room,
          pmTo: pmTo,
          dmTo: dmTo,
          clientId: q.clientId,
          sentAt: sentAt,
          reply: replyTo == null ? null : ApiStickerSendInputReply(id: replyTo),
          opId: q.opId,
        )))
            .id;
      case OcOutboxKind.react:
        await api.react(ApiReactInput(id: p['id'] as String, key: p['key'] as String, on: p['on'] as bool, opId: q.opId));
        return p['id'] as String;
      case OcOutboxKind.edit:
        final cipher = await locator<E2eeService>().sealEdit(q);
        await api.edit(ApiEditInput(id: p['id'] as String, text: cipher == null ? p['text'] as String : '', cipher: cipher, opId: q.opId));
        return p['id'] as String;
      case OcOutboxKind.pin:
        await api.pinMessage(ApiPinMessageInput(id: p['id'] as String, on: p['on'] as bool, opId: q.opId));
        return p['id'] as String;
      case OcOutboxKind.vote:
        await api.pollVote(ApiPollVoteInput(id: p['id'] as String, choice: (p['choice'] as List?)?.cast<int>(), sealed: p['sealed'] as String?, opId: q.opId));
        return p['id'] as String;
      case OcOutboxKind.setting:
        throw StateError('(sent above)');
      case OcOutboxKind.text:
        return (await api.send(ApiSendInput(
          text: text,
          room: room,
          pmTo: pmTo,
          dmTo: dmTo,
          clientId: q.clientId,
          sentAt: sentAt,
          reply: replyTo == null ? null : ApiSendInputReply(id: replyTo),
          preview: (p['preview'] as Map?)?['url'] as String?,
          poll: p['poll'] is Map ? ApiSendInputPoll.fromJson((p['poll'] as Map).cast<String, Object?>()) : null,
          loc: p['loc'] is Map ? ApiPlace.fromJson((p['loc'] as Map).cast<String, Object?>()) : null,
          gif: p['gif'] is Map ? ApiGif.fromJson((p['gif'] as Map).cast<String, Object?>()) : null,
          contact: p['contact'] is Map ? ApiSendInputContact.fromJson((p['contact'] as Map).cast<String, Object?>()) : null,
          opId: q.opId,
        )))
            .id;
    }
  }

  OcUpload _upload(OcQueued q, OcWatch? watch) {
    final f = q.file;
    if (f == null) throw StateError('no file kept for ${q.opId}');
    final file = OcUpload(bytes: f, filename: q.payload['filename'] as String? ?? 'file', contentType: q.payload['contentType'] as String?);
    return watch == null ? file : OcWatchedUpload(file, watch);
  }

  // ---- what changed on the server ----
  /// Ask `sync` from the cursor until nothing more; each page and its cursor are saved together. No cursor yet:
  /// nothing to ask (the first `hello` gives it).
  Future<void> pull() async {
    var cursor = await _state.cursor();
    for (var page = 0; cursor != null && page < 100; page++) {
      if (!canRun() || _stopped) return;
      final r = await locator<ApiService>().api.sync(ApiSyncInput(cursor: cursor));
      await _db.transaction(() async {
        if (r.reset == true) await _db.wipe(all: false);
        await _messages.put(r.messages ?? const [], changes: true);
        await _messages.remove([for (final d in r.deleted ?? const <ApiSyncResultDeletedItem>[]) d.id]);
        await _profiles.put(r.profiles ?? const {});
        // (my lists come whole: the kept hello takes them, so the next start shows them)
        await _state.patchKept({
          if (r.pms != null) 'pms': [for (final x in r.pms!) x.toJson()],
          if (r.groups != null) 'groups': [for (final x in r.groups!) x.toJson()],
          if (r.me != null) 'me': r.me!.toJson(),
        });
        await _state.setCursor(r.cursor);
      });
      _events.add(OcPulled(r));
      if (r.reset == true || !r.more) return;
      cursor = r.cursor;
    }
  }

  /// A `hello` from the stream: keep its messages and people. Another account's data is dropped first (true then).
  /// Its cursor is taken only when there is none yet: an older one still has changes to catch up.
  /// The `hello` itself is kept too (the list shown at the next start, before the stream answers).
  Future<bool> adoptHello(ApiHelloEvent h) async {
    final uid = h.uid;
    if (uid == null) return false;
    final changed = await _db.transaction(() async {
      final other = await _state.owner() != uid;
      if (other) {
        await _db.wipe();
        await _state.setOwner(uid);
      }
      await _messages.put([
        ...h.messages,
        ...h.myDm,
        for (final l in h.pmMsgs.values) ...l,
        for (final l in h.gMsgs.values) ...l,
      ]);
      await _profiles.put(h.profiles);
      await _state.setKept(h.toJson(), now());
      if (h.cursor != null && await _state.cursor() == null) await _state.setCursor(h.cursor!);
      return other;
    });
    if (changed) await locator<ExpiryService>().forgetFiles();
    return changed;
  }

  /// the last `hello` kept for [uid] (with the lists `sync` changed since), and when it came; null: none
  Future<(ApiHelloEvent, DateTime)?> kept(String? uid) async {
    final k = await _state.kept();
    if (k == null) return null;
    try {
      final h = ApiStreamEvent.fromJson(k.$1);
      if (h is! ApiHelloEvent || (uid != null && h.uid != uid) || h.uid != await _state.owner()) return null;
      return (h, DateTime.fromMillisecondsSinceEpoch(k.$2));
    } catch (e) {
      _log.warn('sync: kept hello unreadable', e);
      return null;
    }
  }

  /// What changed on the live stream (my lists, receipts, people): saved at once into the kept `hello`, so the next
  /// start shows what the screen showed, with no wait for the server.
  Future<void> remember(Map<String, Object?> lists, Map<String, ApiProfile> people) => _db.transaction(() async {
        await _profiles.put(people);
        await _state.patchKept(lists);
      });

  /// signed out: forget it all
  Future<void> forget() async {
    stop();
    locator<TransferService>().reset();
    await _db.wipe();
    await locator<ExpiryService>().forgetFiles();
  }
}
