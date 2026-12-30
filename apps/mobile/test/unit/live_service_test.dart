import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/services/live_service.dart';

import '../helpers/oc_test_services.dart';

/// A stream server: each connection gets its own controller; tests push SSE text into it.
class StreamServer {
  final opened = <StreamController<List<int>>>[];

  http.Client client() => MockClient.streaming((req, body) async {
        final c = StreamController<List<int>>();
        opened.add(c);
        return http.StreamedResponse(c.stream, 200, headers: {'content-type': 'text/event-stream'});
      });

  void send(int i, Map<String, Object?> event) => opened[i].add(utf8.encode('data: ${jsonEncode(event)}\n\n'));
}

void main() {
  test('restart while open: no error, the old connection is ignored, hello → live', () async {
    await setUpServices();
    final srv = StreamServer();
    final live = LiveService(client: srv.client);
    locator
      ..unregister<LiveService>()
      ..registerSingleton<LiveService>(live);
    final hello = fixture('hello_member.json');
    final errors = <Object>[];
    await runZonedGuarded(() async {
      live.start();
      await pumpEventQueue();
      srv.send(0, hello);
      await pumpEventQueue();
      expect(live.state, OcLiveState.live);

      live.restart();   // signed in: a new connection
      await pumpEventQueue();
      expect(srv.opened, hasLength(2));
      srv.opened[0].addError(http.ClientException('Connection closed while receiving data'));
      await srv.opened[0].close();
      await pumpEventQueue();
      expect(live.state, OcLiveState.connecting, reason: 'the old connection must not count');

      srv.send(1, hello);
      await pumpEventQueue();
      expect(live.state, OcLiveState.live);
      live.stop();
    }, (e, s) => errors.add(e));
    expect(errors, isEmpty);
  });

  test('started without its screen (a reply from a notification): no stream, so nobody sees me online, until it is opened', () async {
    await setUpServices();
    final srv = StreamServer();
    final live = LiveService(client: srv.client)..startedOffScreen();
    addTearDown(() => WidgetsBinding.instance.removeObserver(live));
    live.start();
    await pumpEventQueue();
    expect(srv.opened, isEmpty);
    live.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(srv.opened, hasLength(1));
    live.stop();
  });
}
