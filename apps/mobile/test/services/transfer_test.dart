// Files on their way: how far they are is said while they move, they can be stopped, and a refusal says why (owner, 30 December
// 2026: "you don't see any progress, it just pops up as failed or success out of nowhere").
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/models/video_cut.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/api/http_transport.dart';
import 'package:talkbie/services/api/oc_watch.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/transfer_service.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';

import '../helpers/oc_test_services.dart';

/// a server that takes the file only when the test says so
class _Held extends FakeServer {
  final gate = <Completer<void>>[];
  OcWatch? watch;

  @override
  Future<Map<String, Object?>> postForm(String path, Map<String, String> fields, Map<String, OcUpload> files) async {
    watch = files.values.whereType<OcWatchedUpload>().firstOrNull?.watch;
    final c = Completer<void>();
    gate.add(c);
    await Future.any([c.future, ?watch?.stopped]);
    if (watch?.isStopped ?? false) throw const OcStopped();
    return super.postForm(path, fields, files);
  }
}

class _Videos extends FakeMedia {
  void Function(double)? part;
  final done = Completer<OcPickedVideo>();

  @override
  Future<OcPickedVideo> videoFrom(String path, {OcVideoCut? cut, OcWatch? watch, void Function(double part)? onPart}) {
    part = onPart;
    return Future.any([done.future, if (watch != null) watch.stopped.then((_) => throw const OcStopped())]);
  }
}

final photo = OcPickedPhoto(upload: OcUpload(bytes: Uint8List(4000), filename: 'a.jpg', contentType: 'image/jpeg'), width: 40, height: 30);

void main() {
  group('over a real connection', () {
    late HttpServer http;
    late OcHttpTransport net;
    late Future<void> Function(HttpRequest r) answer;
    setUp(() async {
      http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      http.listen((r) => unawaited(answer(r).catchError((Object _) {})));
      net = OcHttpTransport(baseUrl: 'http://127.0.0.1:${http.port}', token: () => null, locale: () => 'en');
    });
    tearDown(() async {
      OcHttpTransport.quiet = const Duration(seconds: 60);
      await http.close(force: true);
    });
    final big = Uint8List(12 * 1024 * 1024);
    Future<Map<String, Object?>> send(OcWatch w) => net.postForm('/f', {'room': 'x'}, {'file': OcWatchedUpload(OcUpload(bytes: big, filename: 'v.mp4'), w)});

    test('an upload says how far it is while the server takes it, never far ahead of what the server has', () async {
      var got = 0, ahead = 0;
      final said = <int>[];
      answer = (r) async {
        await for (final c in r) {
          got += c.length;
          if (said.isNotEmpty && said.last - got > ahead) ahead = said.last - got;
          if (got % 7 == 0) await Future<void>.delayed(const Duration(milliseconds: 1));
        }
        r.response.write('{"id":"1"}');
        await r.response.close();
      };
      var total = 0;
      final r = await send(OcWatch(onBytes: (d, t) {
        said.add(d);
        total = t;
      }));
      expect(r['id'], '1');
      expect(said.length, greaterThan(300));
      expect(said.last, total);
      expect(got, total);
      expect([for (var i = 1; i < said.length; i++) if (said[i] <= said[i - 1]) i], isEmpty);
      expect(ahead, lessThan(big.length ~/ 2));
    });

    test('stopped, it ends at once; standing still, it is given up; slow but moving, it goes on', () async {
      answer = (r) => Completer<void>().future;   // (takes nothing)
      final w = OcWatch();
      final clock = Stopwatch()..start();
      Timer(const Duration(milliseconds: 100), w.stop);
      await expectLater(send(w), throwsA(isA<OcStopped>()));
      expect(clock.elapsedMilliseconds, lessThan(1500));

      OcHttpTransport.quiet = const Duration(milliseconds: 400);
      await expectLater(send(OcWatch()), throwsA(isA<OcError>().having((e) => e.offline, 'offline', true)));

      answer = (r) async {
        var n = 0;
        await for (final c in r) {
          n += c.length;
          if (n > 1024 * 1024) {
            n = 0;
            await Future<void>.delayed(const Duration(milliseconds: 100));   // (in all much longer than 400 ms)
          }
        }
        r.response.write('{"id":"2"}');
        await r.response.close();
      };
      clock.reset();
      expect((await send(OcWatch()))['id'], '2');
      expect(clock.elapsedMilliseconds, greaterThan(600));
    });

    test('a download says how far it is, and can be stopped', () async {
      answer = (r) async {
        r.response.contentLength = 4 * 65536;
        for (var i = 0; i < 4; i++) {
          r.response.add(Uint8List(65536));
          await r.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
        await r.response.close();
      };
      final said = <(int, int)>[];
      final at = 'http://127.0.0.1:${http.port}/x';
      expect((await OcHttpTransport.download(at, watch: OcWatch(onBytes: (d, t) => said.add((d, t))))).length, 4 * 65536);
      expect(said.length, greaterThan(2));
      expect(said.last, (4 * 65536, 4 * 65536));
      late final OcWatch w;
      w = OcWatch(onBytes: (_, _) => w.stop());
      await expectLater(OcHttpTransport.download(at, watch: w), throwsA(isA<OcStopped>()));
    });
  });

  test('the service: each file under its own key; the last bytes are "finishing"; an old one doesn\'t end a new one', () {
    final s = TransferService(), seen = <OcTransfer?>[];
    s.of('a').addListener(() => seen.add(s.of('a').value));
    final w = s.begin('a');
    s.prepare('a', .4);
    expect(s.of('a').value!.part, closeTo(.4, .001));
    w.onBytes!(10, 1000);
    w.onBytes!(12, 1000);   // (less than a hundredth further: not said)
    w.onBytes!(500, 1000);
    expect(s.of('a').value!.part, .5);
    expect(s.of('b').value, isNull);
    w.onBytes!(1000, 1000);
    expect((s.of('a').value!.step, s.of('a').value!.canStop, s.of('a').value!.part), (OcStep.finishing, false, null));
    expect(seen.length, 5);
    final again = s.begin('a');
    s.end('a', w);
    expect(s.of('a').value, isNotNull);
    s.stop('a');
    expect(again.isStopped, isTrue);
    s.end('a', again);
    expect(s.of('a').value, isNull);
  });

  group('in a chat', () {
    late _Held server;
    late ConversationViewModel m;
    late _Videos media;
    ChatService chat() => locator<ChatService>();
    ApiMessage last() => chat().messages('lounge').last;

    setUp(() async {
      server = _Held();
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'}, server: server);
      locator.unregister<MediaService>();
      locator.registerSingleton<MediaService>(media = _Videos());
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      chat().attach();
      s.live.emit(fixture('hello_member.json'));
      await settled();
      for (final p in ['receipt', 'presence']) {
        server.on('/chat-api/$p', (_) => {'ok': true});
      }
      server.on('/chat-api/image', (_) => {'id': '6b1e9c1c968bc6553d7416aa'});
      server.on('/chat-api/video', (_) => {'id': '6b1e9c1c968bc6553d7416ab'});
      m = ConversationViewModel(roomId: 'lounge');
    });
    tearDown(() => m.dispose());
    Future<void> until(bool Function() yes) async {
      for (var i = 0; i < 2000 && !yes(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(yes(), isTrue);
    }

    test('a photo: its ring follows the upload, then it is the same photo, sent', () async {
      final going = chat().sendPhoto('lounge', photo);
      await until(() => server.gate.isNotEmpty);
      final msg = last(), ring = m.moving(msg)!;
      expect((ring.waiting, ring.onStop != null, ring.onRetry), (true, true, null));
      server.watch!.onBytes!(1024 * 1024, 4 * 1024 * 1024);
      expect(ring.on.value!.part, .25);
      expect(ring.text(ring.on.value), '1.0 MB of 4.0 MB');
      server.gate.last.complete();
      await going;
      expect(ring.on.value, isNull);
      expect(chat().stateOf(last()), isNot(OcSendState.failed));
      expect(chat().ownPhoto(last()), msg.image!.thumb);   // (no blurred copy between the two)
    });

    test('a file on its way holds nothing up: what I write meanwhile is sent, and keeps its place after it', () async {
      var n = 0;
      server.on('/chat-api/send', (b) => {'id': '6b1e9c1c968bc6553d7416ac'});
      server.on('/chat-api/image', (b) => {'id': '6b1e9c1c968bc6553d74170${n++}'});
      final going = chat().sendPhoto('lounge', photo);
      await until(() => server.gate.isNotEmpty);
      final second = chat().sendPhoto('lounge', photo);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await chat().send('lounge', 'See you there');
      expect(server.paths, contains('/chat-api/send'));
      expect(server.paths, isNot(contains('/chat-api/image')));
      // (files go one after the other: the second one waits its turn)
      expect(server.gate.length, 1);
      expect(last().text, 'See you there');
      server.gate.last.complete();
      await until(() => server.gate.length == 2);
      server.gate.last.complete();
      await Future.wait([going, second]);
      expect(last().text, 'See you there');
    });

    test('several photos: each says which one of how many it is, also kept in the queue', () async {
      var n = 0;
      server.on('/chat-api/image', (b) => {'id': '6b1e9c1c968bc6553d74180${n++}'});
      final going = chat().sendAlbum('lounge', [photo, photo, photo]);
      await until(() => server.gate.isNotEmpty);
      final three = chat().messages('lounge').reversed.take(3).toList().reversed.toList();
      String says(ApiMessage x) => m.moving(x)!.text(m.moving(x)!.on.value);
      server.watch!.onBytes!(1024 * 1024, 4 * 1024 * 1024);
      expect(says(three[0]), '1 of 3 · 1.0 MB of 4.0 MB');
      expect(says(three[2]), '3 of 3 · ${locator<ConfigService>().t('up.waiting')}');
      // (the app opened again meanwhile: read from the queue)
      final again = ChatService()..attach();
      await until(() => again.albumPlace(three[2]) != null);
      expect([for (final x in three) again.albumPlace(x)], [(1, 3), (2, 3), (3, 3)]);
      for (var i = 1; i <= 3; i++) {
        await until(() => server.gate.length == i);
        server.gate.last.complete();
      }
      await going;
      expect(three.map(chat().albumPlace), [null, null, null]);
    });

    test('stopped: it is gone from the chat and is never sent', () async {
      final before = chat().messages('lounge').length;
      final going = chat().sendPhoto('lounge', photo).catchError((Object _) {});
      await until(() => server.gate.isNotEmpty);
      m.moving(last())!.onStop!();
      await going;
      await settled();
      expect(chat().messages('lounge').length, before);
      expect(server.paths, isNot(contains('/chat-api/image')));
      expect(m.moving(chat().messages('lounge').last)!.on.value, isNull);
    });

    test('refused: the server\'s reason is said, and a tap on the ring sends it again', () async {
      server.fail('/chat-api/image', 413, 'This photo is too big.');
      final going = chat().sendPhoto('lounge', photo).catchError((Object _) {});
      await until(() => server.gate.isNotEmpty);
      server.gate.last.complete();
      await going;
      expect(m.failed(last()), isTrue);
      expect(m.failedText(last()), 'This photo is too big. · Tap to try again');
      server.on('/chat-api/image', (_) => {'id': '6b1e9c1c968bc6553d7416aa'});
      m.moving(last())!.onRetry!();
      await until(() => server.gate.length == 2);
      server.gate.last.complete();
      await until(() => !m.failed(last()) && m.moving(last())!.on.value == null);
      expect(server.paths.where((p) => p == '/chat-api/image').length, 2);
    });

    test('a video is in the chat at once, says how far it is with being made smaller, then with being sent', () async {
      final look = OcVideoLook(thumb: Uint8List(0), width: 90, height: 160, seconds: 12);
      final going = chat().sendVideoFrom('lounge', '/x.mov', look, caption: 'Goal');
      await until(() => media.part != null);
      final msg = last(), ring = m.moving(msg)!;
      expect((msg.video!.dur, msg.text), (12, 'Goal'));
      media.part!(.4);
      expect(ring.text(ring.on.value), 'Preparing 40%');
      media.done.complete(OcPickedVideo(upload: OcUpload(bytes: Uint8List(9000), filename: 'video.mp4'), thumb: OcUpload(bytes: Uint8List(0), filename: 't.jpg'), width: 90, height: 160, seconds: 12));
      await until(() => server.gate.isNotEmpty);
      expect(last().clientId, msg.clientId);
      server.watch!.onBytes!(3, 4);
      expect(ring.on.value!.part, .75);
      server.gate.last.complete();
      await going;
      expect(chat().messages('lounge').where((x) => x.clientId == msg.clientId).length, 1);
    });

    test('a video stopped while it is made smaller is gone, and nothing is said', () async {
      final before = chat().messages('lounge').length;
      final going = chat().sendVideoFrom('lounge', '/x.mov', OcVideoLook(thumb: Uint8List(0), width: 90, height: 160, seconds: 12));
      await until(() => media.part != null);
      m.moving(last())!.onStop!();
      await going;
      expect(chat().messages('lounge').length, before);
      expect(server.gate, isEmpty);
    });
  });
}
