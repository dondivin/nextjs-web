import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/oc_error.dart';
import '../ui/widgets/common/oc_toast.dart';
import 'api/oc_watch.dart';
import 'api/generated/api_models.g.dart';
import 'break_service.dart';
import 'call_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'logger_service.dart';
import 'media_service.dart';
import 'session_service.dart';
import 'toast_service.dart';

/// Something shared into TalkBie from another app: its text, and how many files come with it.
typedef OcShared = ({String id, String text, int files});

/// One shared file, ready to send (exactly one of the three).
class OcSharedItem {
  const OcSharedItem({this.photo, this.video, this.doc});
  final OcPickedPhoto? photo;
  final OcPickedVideo? video;
  final OcPickedDoc? doc;
}

/// What came of reading the shared files: those that can be sent, and why another can't (a text to show).
typedef OcSharedFiles = ({List<OcSharedItem> items, String? problem});

/// Sharing into TalkBie from other apps: a link, a text, photos, videos, documents. The only code that talks to the
/// phone's side of it (Android: Shares.kt, reached through ShareActivity; iPhone: Shares.swift, with the TalkBieShare
/// extension), which keeps what was shared until it is taken here. Then the Send-to page opens; what is sent takes the
/// same way as from a chat ([ChatService]: the send queue, sealed where the chat is sealed).
class ShareService with WidgetsBindingObserver {
  static const channel = MethodChannel('talkbie/share');

  /// off in tests (no phone there)
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  /// as many as one album
  static const maxFiles = 10;

  final _log = locator<LoggerService>();
  bool _home = false, _watching = false;

  /// The chat list is up (StartService): what was shared is looked for now, and each time the app comes back.
  Future<void> home() async {
    _home = true;
    if (!_watching) {
      _watching = true;
      WidgetsBinding.instance.addObserver(this);
      if (enabled) channel.setMethodCallHandler((c) async => c.method == 'shared' ? unawaited(check()) : null);
    }
    final t = locator<ConfigService>().t;
    unawaited(tell('words', {'open': t('share.openApp'), 'reading': t('share.reading'), 'close': t('md.close'), 'failed': t('app.pickFailed')}));   // (the iPhone's extension can't ask the server)
    await check();
  }

  void signedOut() => _home = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(check());
  }

  /// Something was shared: the page to choose the chats. Signed out: it waits until someone is signed in.
  Future<void> check() async {
    if (!_home || !locator<SessionService>().signedIn || locator<BreakService>().on) return;
    final r = await tell('take');
    if (r is! Map) return;
    final OcShared s = (id: r['id'] as String? ?? '', text: (r['text'] as String? ?? '').trim(), files: (r['files'] as num?)?.toInt() ?? 0);
    if (s.text.isEmpty && s.files == 0) return;
    final nav = locator<NavigationService>();
    if (!locator<CallService>().busy) nav.popUntil((r) => r.isFirst);
    unawaited(nav.navigateToShareView(shared: s));
  }

  /// The shared files, brought to the phone and made ready: photos scaled down, videos squeezed, the server's limits
  /// checked. Those that can't be sent are left out, with the first reason.
  /// [onPart]: how far all of them are (0–1); [watch]: left before the end, the rest is not made ready.
  Future<OcSharedFiles> read(OcShared s, {OcWatch? watch, void Function(double part)? onPart}) async {
    if (s.files == 0) return (items: const <OcSharedItem>[], problem: null);
    final t = locator<ConfigService>().t;
    final media = locator<MediaService>();
    final list = await tell('files', {'id': s.id});
    final items = <OcSharedItem>[];
    String? problem;
    final all = list is List ? list : const <Object?>[];
    for (var i = 0; i < all.length; i++) {
      if (watch?.isStopped ?? false) break;
      onPart?.call(i / all.length);
      final x = all[i];
      final f = x is Map ? x : const <Object?, Object?>{};
      final path = f['path'] as String?, name = f['name'] as String? ?? '';
      try {
        if (path == null) throw const OcMediaLimit('app.pickFailed');
        items.add(switch (f['kind']) {
          'photo' => OcSharedItem(photo: await media.photoFrom(path, name)),
          'video' => OcSharedItem(video: await media.videoFrom(path, watch: watch, onPart: (p) => onPart?.call((i + p) / all.length))),
          _ => OcSharedItem(doc: await media.docFrom(path, name)),
        });
      } on OcMediaLimit catch (e) {
        problem ??= t(e.key, e.args);
      } on OcStopped {
        break;
      } catch (e) {
        _log.warn('share: a file could not be read', e);
        problem ??= t('app.pickFailed');
      }
    }
    if (items.isEmpty) problem ??= t('app.pickFailed');
    if (s.files > maxFiles) problem ??= t('share.tooMany', {'n': maxFiles});
    return (items: items, problem: problem);
  }

  /// Sends it to each chat; the text goes with the first file. All of it is kept in the send queue before the first upload
  /// starts: closing the app then loses nothing. What is refused is said, and stays in its chat to send again.
  Future<void> send(OcShared s, List<String> rooms, String text, List<OcSharedItem> items, {ApiMessagePreview? preview}) async {
    final chat = locator<ChatService>(), toast = locator<ToastService>(), t = locator<ConfigService>().t;
    final held = <String>[];
    var gone = false;
    String? failed;
    Future<void> tryIt(Future<void> Function() work) async {
      try {
        await work();
      } on OcError catch (e) {
        failed ??= e.message ?? t('chat.sendFailed');
      } catch (e, st) {
        _log.error('share: not sent', e, st);
        failed ??= t('chat.sendFailed');
      }
    }

    for (final room in rooms) {
      if (items.isEmpty) {
        await tryIt(() => chat.send(room, text, preview: chat.mayLink(room) ? preview : null, hold: held));
        continue;
      }
      var caption = text;
      String take() {
        final c = caption;
        caption = '';
        return c;
      }

      final photos = [for (final i in items) ?i.photo];
      if (photos.isNotEmpty) await tryIt(() => chat.sendAlbum(room, photos, caption: take(), hold: held));
      for (final i in items) {
        if (i.video case final v?) await tryIt(() => chat.sendVideo(room, v, caption: take(), hold: held));
        if (i.doc case final d?) await tryIt(() => chat.sendDocument(room, d, caption: take(), hold: held));
      }
    }
    await done(s);   // (the queue has its own copies)
    await tryIt(() async => gone = await chat.sendHeld(held));
    if (failed case final why?) {
      toast.show(why, kind: OcToastKind.bad);
    } else if (gone && rooms.length > 1) {
      toast.show(t('share.done', {'n': rooms.length}), kind: OcToastKind.ok);   // (one chat: it is on screen; no network: they wait, nothing is claimed)
    }
  }

  /// sent, or left: the phone's copies go
  Future<void> done(OcShared s) => tell('done', {'id': s.id});

  @protected
  Future<Object?> tell(String method, [Map<String, Object?>? args]) async {
    if (!enabled) return null;
    try {
      return await channel.invokeMethod<Object?>(method, args);
    } catch (e) {
      _log.warn('share: $method did not reach the phone', e);
      return null;
    }
  }
}
