import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:stacked_services/stacked_services.dart';

import '../app/app.locator.dart';
import '../app/app.router.dart';
import '../models/oc_error.dart';
import 'break_service.dart';
import 'call_service.dart';
import 'chat_service.dart';
import 'config_service.dart';
import 'e2ee_service.dart';
import 'live_service.dart';
import 'logger_service.dart';
import 'session_service.dart';
import 'sync_service.dart';

/// Message notifications on this phone: an encrypted message is opened for its notification, a reply written in one is
/// sent, a tap opens its chat, reading a chat removes its notification. The only code that talks to the phone's side of it (Android: Notices.kt, which also draws them;
/// iPhone: Notices.swift).
///
/// A reply goes through [ChatService] like any message: into the send queue, sealed where the chat is sealed, sent again
/// later when there is no network. The app is never run twice for it: when it is closed, the phone starts the whole app
/// without its screen, and opening it afterwards shows that same one (two would both use the encryption keys).
class NoticeService {
  static const channel = MethodChannel('talkbie/notices');

  /// off in tests (no phone there)
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  /// how long opening an encrypted message for its notification may take (it shows "New message" meanwhile)
  static Duration opensIn = const Duration(seconds: 15);

  /// how long a reply may wait for the app to be ready, then for the server (the phone gives about 30 s in all)
  static Duration readyIn = const Duration(seconds: 12), sentIn = const Duration(seconds: 12);

  final _log = locator<LoggerService>();

  /// First thing at start: may the phone hand things over, and is the app on screen? False: it was started without its
  /// screen, for a reply (it stays offline to the others, and app lock asks nothing until it is opened).
  Future<bool> begin() async {
    if (!enabled) return true;
    channel.setMethodCallHandler(handle);
    final r = await tell('begin');
    if (r is! Map) return true;
    final room = r['open'];
    if (room is String && room.isNotEmpty) _open = room;
    return r['front'] != false;
  }

  @visibleForTesting
  Future<Object?> handle(MethodCall c) async {
    final a = (c.arguments as Map?)?.cast<String, Object?>() ?? const {};
    final room = a['room'] as String? ?? '';
    if (room.isEmpty) return null;
    switch (c.method) {
      case 'reply':
        return reply(room, a['text'] as String? ?? '', key: a['key'] as String? ?? '', messageId: a['id'] as String?);
      case 'read':
        return read(a['id'] as String? ?? '');
      case 'open':
        await open(room);
    }
    return null;
  }

  // ---- a reply ----
  /// `{ok: true}`: sent, or kept in the send queue until there is a network. `{ok: false, why}`: not sent (the
  /// notification says so and shows what was written).
  Future<Map<String, Object?>> reply(String room, String text, {required String key, String? messageId}) async {
    if (text.trim().isEmpty || !await _ready()) return {'ok': false};
    final chat = locator<ChatService>();
    try {
      await chat.sendFromNotice(room, text, key: key, messageId: messageId).timeout(sentIn);
      return {'ok': true};
    } on TimeoutException {
      return {'ok': await chat.isQueued(key)};
    } on OcError catch (e) {
      return {'ok': false, 'why': ?e.message};
    } catch (e, s) {
      _log.error('notices: the reply was not sent', e, s);
      return {'ok': false};
    }
  }

  // ---- what an encrypted message says ----
  /// The server can't read it, so its push has no text: this phone takes the message, opens it and gives its words, as
  /// the chat list shows them (`{said}`). Null: not here in time, or it can't be opened on this phone.
  Future<Map<String, Object?>?> read(String id) async {
    final until = DateTime.now().add(opensIn);
    if (id.isEmpty || !await _ready()) return null;
    final chat = locator<ChatService>(), e2ee = locator<E2eeService>();
    if (chat.held(id) == null) unawaited(locator<SyncService>().run());   // (the live stream is closed in the background)
    while (DateTime.now().isBefore(until)) {
      final m = chat.held(id);
      final open = m == null ? null : e2ee.isOpen(m);
      if (open == false) return null;
      if (open == true) {
        final said = chat.messagePreview(m!).trim();
        return said.isEmpty ? null : {'said': String.fromCharCodes(said.runes.take(400))};
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    return null;
  }

  /// the app has just been started for this: signed in, and the chats kept on the phone are read
  Future<bool> _ready() async {
    final until = DateTime.now().add(readyIn);
    while (true) {
      if (locator<SessionService>().signedIn && locator<ChatService>().uid != null) return true;
      if (!DateTime.now().isBefore(until)) return false;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  // ---- a tap ----
  /// the "chat" of a notification about a chat request
  static const requests = 'requests';

  String? _open;
  bool _home = false;

  /// The chat of a tapped notification, over the chat list (at once, or when the app gets there).
  Future<void> open(String room) async {
    if (!_home) {
      _open = room;
      return;
    }
    _open = null;
    if (!locator<SessionService>().signedIn || locator<BreakService>().on) return;
    if (locator<LiveService>().room == room) return;   // (it is the chat on screen)
    final nav = locator<NavigationService>();
    if (!locator<CallService>().busy) nav.popUntil((r) => r.isFirst);   // (a call keeps its screen, under the chat)
    // (somebody asks to chat: their request is with the others)
    unawaited(room == requests ? nav.navigateToRequestsView() : nav.navigateToConversationView(roomId: room));
  }

  /// the chat list is up (StartService)
  void home() {
    _home = true;
    final room = _open;
    if (room != null) unawaited(open(room));
  }

  // ---- telling the phone ----
  /// The words of the Reply button, in the app's language (iPhone keeps them; Android gets them with each message).
  Future<void> words() async {
    final t = locator<ConfigService>().t;
    await tell('words', {'reply': t('chat.reply'), 'send': t('fwd.send'), 'hint': t('push.replyHint'), 'failed': t('push.notSent')});
  }

  /// iPhone: asks once whether notifications may show, then gives Apple's address of this phone (null: Apple gave none).
  Future<String?> appleToken() async => await tell('token') as String?;

  /// This chat was read: its notification goes.
  Future<void> clear(String room) => tell('clear', {'room': room});

  /// Signed out: none of the account's notifications stay.
  Future<void> signedOut() async {
    _home = false;
    _open = null;
    await tell('clear', const {});
  }

  @protected
  Future<Object?> tell(String method, [Map<String, Object?>? args]) async {
    if (!enabled) return null;
    try {
      return await channel.invokeMethod<Object?>(method, args);
    } catch (e) {
      _log.warn('notices: $method did not reach the phone', e);
      return null;
    }
  }
}
