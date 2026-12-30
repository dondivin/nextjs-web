import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../constants/oc_env.dart';
import '../constants/oc_limits.dart';
import '../utils/sse.dart';
import 'api/generated/api_client.g.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'config_service.dart';
import 'logger_service.dart';
import '../models/oc_renew.dart';
import 'session_service.dart';

enum OcLiveState {
  /// not started (or the app is in the background)
  idle,
  connecting,

  /// `hello` received: the chat is live
  live,

  /// no `hello` in time / the stream keeps failing: show "chat unavailable" (it keeps retrying)
  unavailable,
}

/// The one live stream of the app (GET /chat-api/stream, docs/CHAT-MOBILE-API.md §7). Every feature listens to
/// [events]; nobody opens a stream of their own. It reconnects by itself (4 s), sends `presence` every 60 s, tells
/// the server which conversation is on screen, and closes while the app is in the background (so notifications
/// arrive for every chat). During a call it stays open in the background ([hold]).
class LiveService with ListenableServiceMixin, WidgetsBindingObserver {
  LiveService({http.Client Function()? client}) : _newClient = client ?? http.Client.new {
    listenToReactiveValues([_state]);
    WidgetsBinding.instance.addObserver(this);
  }

  final http.Client Function() _newClient;
  final _log = locator<LoggerService>();
  final _events = StreamController<ApiStreamEvent>.broadcast();
  final _state = ReactiveValue<OcLiveState>(OcLiveState.idle);

  http.Client? _client;
  StreamSubscription<Map<String, Object?>>? _sub;
  Completer<void>? _abort;
  Timer? _retry, _helloTimer, _presenceTimer;
  bool _wanted = false;

  /// which connection is current: events and errors of an older one (closed on purpose) are ignored
  int _gen = 0;
  String? _room;
  ApiHelloEvent? _hello;

  /// every event of the stream (`hello` first after each connection: replace all state with it)
  Stream<ApiStreamEvent> get events => _events.stream;
  OcLiveState get state => _state.value;

  /// the conversation on screen
  String? get room => _room;

  /// the last `hello` (null before the first one)
  ApiHelloEvent? get hello => _hello;

  /// this connection's id, needed by `presence`
  String? get conn => _hello?.conn;

  /// Open the stream (after start-up, and again after signing in or out: the server sees a new person).
  void start() {
    _wanted = true;
    if (!_offScreen) _connect();
  }

  /// The app was started without its screen (a reply from a notification): no stream until it is opened, so nobody
  /// sees me online for it.
  void startedOffScreen() => _offScreen = true;
  bool _offScreen = false;

  /// the app is in front of me (what comes in an open chat is seen)
  bool get onScreen => !_offScreen;

  /// A call is on: the stream carries it (they hang up, somebody joins, a new path after a network change), so it stays
  /// open when I leave the app, until the call is over.
  void hold(bool on) {
    if (_held == on) return;
    _held = on;
    if (!_offScreen || !_wanted) return;
    if (!on) {
      _rest();
    } else if (_state.value == OcLiveState.idle) {
      _connect();   // (answered without opening the app)
    }
  }

  bool _held = false;

  void _rest() {
    _close();
    _state.value = OcLiveState.idle;
  }

  void stop() {
    _wanted = false;
    _close();
    _state.value = OcLiveState.idle;
  }

  /// reconnect now (signed in / out, `rolesChanged`)
  void restart() {
    _close();
    if (_wanted) _connect();
  }

  /// The conversation on screen (null = none). The server uses it for "typing" and to skip notifications of the
  /// chat that is open.
  Future<void> setRoom(String? room, {bool typing = false}) async {
    _room = room;
    await _presence(typing: typing);
  }

  Future<void> _connect() async {
    _close();
    _state.value = OcLiveState.connecting;
    final locale = locator<ConfigService>().locale;
    final session = locator<SessionService>();
    final gen = ++_gen;
    await session.ensureFresh();   // (a token that runs out within a day is renewed with the phone's key first)
    if (gen != _gen) return;   // closed or connected again while it renewed
    final token = session.token;
    final abort = _abort = Completer<void>();
    final req = http.AbortableRequest('GET', Uri.parse('${OcEnv.apiBase}${OcApi.streamPath}?locale=$locale'), abortTrigger: abort.future)
      ..headers.addAll({'accept': 'text/event-stream', 'x-oc-locale': locale, if (token != null) 'authorization': 'JWT $token'});
    _helloTimer = Timer(OcLimits.helloTimeout, () {
      if (_state.value != OcLiveState.live) _state.value = OcLiveState.unavailable;
    });
    try {
      final client = _client = _newClient();
      final res = await client.send(req);
      if (gen != _gen) return;   // closed while it was opening
      if (res.statusCode == 401 && token != null) {
        // the token was refused: renew it with the phone's key (the retry after this uses it); a sign-in the server ended is over
        if (await session.renew() == OcRenew.revoked) await session.ended(byServer: true);
      }
      if (res.statusCode != 200) throw http.ClientException('stream answered ${res.statusCode}');
      _sub = res.stream.transform(utf8.decoder).transform(const LineSplitter()).transform(const OcSseDecoder()).listen(
            (e) {
              if (gen == _gen) _onEvent(e);
            },
            onError: (Object e) {
              if (gen == _gen) _lost(e);
            },
            onDone: () {
              if (gen == _gen) _lost('closed');
            },
            cancelOnError: true,
          );
    } catch (e) {
      if (gen == _gen) _lost(e);
    }
  }

  void _onEvent(Map<String, Object?> json) {
    final ApiStreamEvent e;
    try {
      e = ApiStreamEvent.fromJson(json);
    } on Object catch (err) {
      _log.warn('live: an event did not match the API description (${json['type']})', err);
      return;
    }
    if (e is ApiHelloEvent) {
      _hello = e;
      _state.value = OcLiveState.live;
      _helloTimer?.cancel();
      _presenceTimer?.cancel();
      _presenceTimer = Timer.periodic(OcLimits.presenceEvery, (_) => _presence());
      _presence();
    } else if (e is ApiErrorEvent) {
      _state.value = OcLiveState.unavailable;
    } else if (e is ApiRolesChangedEvent) {
      Future.microtask(restart);
    }
    _events.add(e);
  }

  void _lost(Object why) {
    _log.info('live: stream lost ($why), retrying');
    _close();
    if (_state.value == OcLiveState.live) _state.value = OcLiveState.connecting;
    if (_wanted) _retry = Timer(OcLimits.reconnect, _connect);
  }

  Future<void> _presence({bool typing = false}) async {
    final c = conn;
    if (c == null || _state.value != OcLiveState.live) return;
    // (off screen no chat is open: notifications come for every one)
    try {
      await locator<ApiService>().api.presence(ApiPresenceInput(conn: c, room: _offScreen ? null : _room, typing: typing && !_offScreen));
    } catch (e) {
      _log.warn('live: presence failed', e);
    }
  }

  void _close() {
    _retry?.cancel();
    _helloTimer?.cancel();
    _presenceTimer?.cancel();
    _gen++;
    if (_abort != null && !_abort!.isCompleted) _abort!.complete();
    final sub = _sub;
    _sub = null;
    // cancelling an open stream ends with "connection closed": expected here
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
    _client?.close();
    _client = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_offScreen) return;   // (`hidden`, then `paused`: left once)
      _offScreen = true;
      if (!_wanted) return;
      // tell the server nothing is on screen (so notifications come for every chat), then let go of the stream
      _presence().whenComplete(() {
        if (_offScreen && !_held && _wanted) _rest();   // (not when I'm back already)
      });
    } else if (state == AppLifecycleState.resumed) {
      final back = _offScreen;
      _offScreen = false;
      if (back) notifyListeners();   // (what came in the open chat meanwhile is seen now)
      if (!_wanted) return;
      if (_state.value == OcLiveState.idle) {
        _connect();
      } else if (back) {
        _presence();
      }
    }
  }
}
