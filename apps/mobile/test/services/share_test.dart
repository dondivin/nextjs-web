// Sharing into TalkBie from another app (ShareService and the Send-to page): what the phone hands over, as Shares.kt and
// Shares.swift do.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/models/video_cut.dart';
import 'package:talkbie/services/api/oc_watch.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart' show OcUpload;
import 'package:talkbie/services/break_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/share_service.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/share/share_view.dart';
import 'package:talkbie/ui/views/share/share_viewmodel.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2', pm = 'pm:$ben';

class PhoneShare extends ShareService {
  /// what another app shared, waiting on the phone
  Map<String, Object?>? waiting;
  List<Object?> files = [];
  final done_ = <String>[];

  @override
  Future<Object?> tell(String method, [Map<String, Object?>? args]) async {
    switch (method) {
      case 'take':
        final w = waiting;
        waiting = null;
        return w;
      case 'files':
        return files;
      case 'done':
        done_.add(args!['id']! as String);
    }
    return null;
  }
}

class _Media extends FakeMedia {
  @override
  Future<OcPickedPhoto> photoFrom(String path, String name) async =>
      OcPickedPhoto(upload: OcUpload(bytes: const [1, 2, 3], filename: name, contentType: 'image/jpeg'), width: 40, height: 30);

  @override
  Future<OcPickedVideo> videoFrom(String path, {OcVideoCut? cut, OcWatch? watch, void Function(double part)? onPart}) async => throw const OcMediaLimit('app.videoTooLong', {'n': 60});
}

typedef Phone = ({ChatService chat, FakeServer server, FakeNavigation nav, PhoneShare share, String Function(String, [Map<String, Object>]) t});

Future<Phone> phone({bool signedIn = true}) async {
  final s = await setUpServices(secrets: {if (signedIn) OcStorageKeys.token: 't', if (signedIn) OcStorageKeys.name: 'Ana Test'});
  final share = PhoneShare();
  locator
    ..unregister<ShareService>()
    ..registerSingleton<ShareService>(share)
    ..unregister<MediaService>()
    ..registerSingleton<MediaService>(_Media());
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  final chat = locator<ChatService>()..attach();
  if (signedIn) s.live.emit(fixture('hello_member.json'));
  await settled();
  return (chat: chat, server: s.server, nav: s.nav, share: share, t: locator<ConfigService>().t);
}

/// (keeping a message in the phone's database takes a moment)
Future<void> until(bool Function() ok) async {
  for (var i = 0; i < 100 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  await settled();
}

const OcShared words = (id: 's1', text: 'Kick-off is at 8', files: 0);

void main() {
  List<Map<String, Object?>> sends(FakeServer s) => [for (final c in s.calls) if (c.$1 == '/chat-api/send') c.$2];
  int opened(FakeNavigation n) => n.log.where((l) => l.contains(Routes.shareView)).length;

  group('opening the page', () {
    test('what was shared opens Send to once: at the start, and when the app comes back', () async {
      final x = await phone();
      x.share.waiting = {'id': 's1', 'text': ' Hello ', 'files': 0};
      await x.share.home();
      expect(opened(x.nav), 1);
      expect((x.nav.args.last! as ShareViewArguments).shared, (id: 's1', text: 'Hello', files: 0));
      await x.share.check();
      expect(opened(x.nav), 1, reason: 'taken: not again');
      x.share
        ..waiting = {'id': 's2', 'text': '', 'files': 2}
        ..didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settled();
      expect(opened(x.nav), 2);
    });

    test('nobody signed in: it stays on the phone until someone is', () async {
      final x = await phone(signedIn: false);
      x.share.waiting = {'id': 's1', 'text': 'Hello', 'files': 0};
      await x.share.home();
      expect(opened(x.nav), 0);
      expect(x.share.waiting, isNotNull);
    });

    test('on a break it waits (the chat list says so), and opens when the break ends', () async {
      final x = await phone();
      final breaks = locator<BreakService>();
      await breaks.start(OcBreakLength.day);
      x.share.waiting = {'id': 's1', 'text': '', 'files': 1};
      await x.share.home();
      expect(opened(x.nav), 0);
      expect(x.share.waiting, isNotNull);
      await breaks.stop();
      await settled();
      expect(opened(x.nav), 1);
    });

    // File managers call the same PDF by different types, and send several files together as "*/*": a list of types here
    // left TalkBie out of their menu, or opened it with nothing (owner, 2027-01-01).
    test('Android: offered for every file, one or several, and every form of a share is read', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      final share = manifest.substring(manifest.indexOf('android:name=".ShareActivity"'));
      final filters = share.substring(0, share.indexOf('</activity>')).split('<intent-filter>').skip(1).toList();
      expect(filters, hasLength(2));
      for (final f in filters) {
        expect(RegExp('mimeType="([^"]+)"').allMatches(f).map((m) => m[1]), ['*/*']);
      }
      final kotlin = File('android/app/src/main/kotlin/com/talkbie/app/Shares.kt').readAsStringSync();
      for (final form in ['is Iterable<*>', 'is Array<*>', 'i.clipData', 'uri(i.data)', 'putExtra(Shares.LOST, 1)']) {
        expect(kotlin, contains(form));
      }
    });

    test('nothing in it: no page', () async {
      final x = await phone();
      x.share.waiting = {'id': 's1', 'text': '  ', 'files': 0};
      await x.share.home();
      expect(opened(x.nav), 0);
    });
  });

  group('sending', () {
    test('one chat: the words go there and it opens', () async {
      final x = await phone();
      final m = ShareViewModel(shared: words);
      await m.start();
      expect(m.canSend, isFalse, reason: 'no chat picked');
      m.toggle(pm);
      expect(m.canSend, isTrue);
      x.server.on('/chat-api/send', (_) => {'id': '6b1e9c1c968bc6553d7414ff'});
      await m.send();
      expect(x.nav.log.last, contains(Routes.conversationView));
      expect(x.chat.messages(pm).last.text, words.text, reason: 'at once');
      await until(() => sends(x.server).isNotEmpty);
      expect(sends(x.server), hasLength(1));
      m.dispose();
      await settled();
      expect(x.share.done_, ['s1'], reason: 'the phone lets go of it, once');
    });

    test('a link: its card shows on the page and goes with it', () async {
      final x = await phone();
      x.server
        ..on('/chat-api/link-preview', (b) => {'preview': {'url': '${b['url']}/', 'title': 'Line-ups', 'site': 'BBC'}})
        ..on('/chat-api/send', (_) => {'id': '6b1e9c1c968bc6553d7414ff'});
      final m = ShareViewModel(shared: (id: 's1', text: 'Look https://bbc.com/sport', files: 0));
      await m.start();
      await until(() => m.link != null);
      expect(m.link!.title, 'Line-ups');
      m.toggle(pm);
      await m.send();
      await until(() => sends(x.server).isNotEmpty);
      expect(x.chat.messages(pm).last.preview?.title, 'Line-ups');
      m.dispose();
    });

    test('several chats: each gets it, and the app goes back', () async {
      final x = await phone();
      final m = ShareViewModel(shared: words);
      await m.start();
      final two = m.rooms.take(2).map((r) => r.id).toList();
      two.forEach(m.toggle);
      var n = 0;
      x.server.on('/chat-api/send', (_) => {'id': '6b1e9c1c968bc6553d7414f${n++}'});   // (each message has its own)
      await m.send();
      expect(x.nav.log.last, startsWith('back'));
      await until(() => sends(x.server).length == 2);
      for (final r in two) {
        expect(x.chat.messages(r).last.text, words.text);
      }
      m.dispose();
    });

    test('all of it is in the send queue before the first one leaves: closing the app then loses nothing', () async {
      final x = await phone();
      final two = [OcRoomIds.support, pm];
      var kept = 0;
      x.server.on('/chat-api/send', (_) {
        kept = two.where((r) => x.chat.messages(r).last.text == words.text).length;
        throw OcError(status: 0, message: 'offline', path: '/chat-api/send');
      });
      await x.share.send(words, two, words.text, const []);
      expect(kept, 2);
      expect((await locator<SyncService>().outbox.all()).map((q) => q.room), two);
      expect(x.share.done_, ['s1'], reason: 'the queue has its own copy');
    });

    test('a text the chat refuses stays on the page, and nothing is sent', () async {
      final x = await phone();
      final m = ShareViewModel(shared: (id: 's1', text: 'See https://bbc.com', files: 0));
      await m.start();
      m.toggle(OcRoomIds.lounge);
      expect(m.picked, [OcRoomIds.lounge]);
      final before = x.nav.log.length;
      await m.send();
      await settled();
      expect(sends(x.server), isEmpty);
      expect(x.nav.log.length, before);
      m.dispose();
    });

    test('left without sending: the phone lets go of the files', () async {
      final x = await phone();
      final m = ShareViewModel(shared: words);
      await m.start();
      m.dispose();
      await settled();
      expect(x.share.done_, ['s1']);
    });
  });

  group('files', () {
    test('photos and a document go, the caption once; what is refused is left out and said', () async {
      final x = await phone();
      final dir = Directory.systemTemp.createTempSync('share_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final pdf = File('${dir.path}/0.pdf')..writeAsStringSync('%PDF-1.4');
      x.share.files = [
        {'kind': 'photo', 'path': '${dir.path}/a.jpg', 'name': 'a.jpg'},
        {'kind': 'photo', 'path': '${dir.path}/b.jpg', 'name': 'b.jpg'},
        {'kind': 'doc', 'path': pdf.path, 'name': 'Tickets.pdf'},
        {'kind': 'video', 'path': '${dir.path}/c.mp4', 'name': 'c.mp4'},
      ];
      final m = ShareViewModel(shared: (id: 's1', text: '', files: 4));
      expect(m.reading, isTrue);
      await m.start();
      expect(m.items, hasLength(3));
      expect(m.items![2].doc!.name, 'Tickets.pdf');
      expect(m.problem, x.t('app.videoTooLong', {'n': 60}));
      m.text.text = 'For tonight';
      m.toggle(pm);
      final before = x.chat.messages(pm).length;
      await m.send();
      await until(() => x.chat.messages(pm).length >= before + 3);
      final mine = x.chat.messages(pm).skip(before).toList();
      expect(mine.where((e) => e.text == 'For tonight'), hasLength(1));
      expect([for (final e in mine) (e.image != null, e.doc?.name)], [(true, null), (true, null), (false, 'Tickets.pdf')]);
      m.dispose();
    });

    test('none can be read: it says why, and there is nothing to send', () async {
      final x = await phone();
      x.share.files = [<String, Object?>{}, {'kind': 'doc', 'path': '/nowhere/x.exe', 'name': 'x.exe'}];
      final m = ShareViewModel(shared: (id: 's1', text: '', files: 2));
      await m.start();
      m.toggle(pm);
      expect(m.nothing, isTrue);
      expect(m.canSend, isFalse);
      expect(m.problem, x.t('app.pickFailed'));
      m.dispose();
    });

    test('more than ten: ten go, and it says so', () async {
      final x = await phone();
      x.share.files = [for (var i = 0; i < 10; i++) {'kind': 'photo', 'path': '/p/$i', 'name': '$i.jpg'}];
      final r = await x.share.read((id: 's1', text: '', files: 14));
      expect(r.items, hasLength(10));
      expect(r.problem, x.t('share.tooMany', {'n': 10}));
    });

    test('chats that take no files are not offered for files, only for words', () async {
      final x = await phone();
      final all = ShareViewModel(shared: words), some = ShareViewModel(shared: (id: 's2', text: '', files: 1));
      expect(some.rooms.map((r) => r.id), [for (final r in all.rooms) if (x.chat.canAttach(r.id)) r.id]);
      all.dispose();
      some.dispose();
    });
  });

  testWidgets('the page: the words, a chat ticked, Send', (tester) async {
    late Phone x;
    await tester.runAsync(() async => x = await phone());
    await tester.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat), home: const ShareView(shared: words)));
    await tester.pump();
    expect(find.text(words.text), findsOneWidget);
    await tester.runAsync(() async {
      await tester.ensureVisible(find.byKey(const Key('pick-$pm')));
      await tester.tap(find.byKey(const Key('pick-$pm')));
      await settled();
    });
    await tester.pump();
    expect(find.text(x.t('fwd.sendN', {'n': 1})), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('share-send')));
      await settled();
    });
    expect(x.chat.messages(pm).last.text, words.text);
    await tester.pumpWidget(const SizedBox());
  });
}
