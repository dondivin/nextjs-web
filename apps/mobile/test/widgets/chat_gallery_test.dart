// The viewer inside a real conversation: it slides through every photo and video of the chat, and the chat goes along, so that
// closing is at the one on screen (owner, 30 December 2026).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/message_files_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/ui/common/oc_media_spots.dart';
import 'package:talkbie/ui/common/theme/oc_tokens.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/media_viewer/media_viewer_view.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', room = 'pm:${me}_$ben';
const dot = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
String id(int n) => '6b1e9c1c968bc6553d74${(4096 + n).toRadixString(16)}';

/// minute [n] of the chat: a photo every 7th, a video every 21st, one GIF (35), words between them
Map<String, Object?> message(int n, {int of = 60}) => {
      'id': id(n),
      'by': n.isEven ? ben : me,
      'text': n % 7 == 0 ? '' : 'message $n',
      'ts': DateTime.now().millisecondsSinceEpoch - (of - n) * 60000 - 20000,
      'room': room,
      'reactions': <String, Object?>{},
      if (n == 35) 'gif': {'url': 'https://static.klipy.com/g.webp', 'w': 400, 'h': 300} else if (n % 21 == 0) 'video': {'url': '/v$n.mp4', 'dur': 12, 'w': 400, 'h': 300, 'size': 3000000, 'thumb': dot} else if (n % 7 == 0) 'image': {'url': '/p$n.jpg', 'w': 400, 'h': 300, 'thumb': dot},
    };

void main() {
  testWidgets('from the newest to the oldest and back: the chat is at the one on screen, and the picture flies into it', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    late FakeNavigation nav;
    late FakeServer server;
    await t.runAsync(() async {
      final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
      nav = s.nav;
      server = s.server;
      await locator<ConfigService>().load();
      await locator<SessionService>().restore();
      locator<ChatService>().attach();
      locator<ApiService>().download = (url, {watch}) async => base64Decode(dot.split(',').last);
      s.live.emit(fixture('hello_member.json'));
      for (var n = 20; n < 60; n++) {
        s.live.emit({'type': 'msg', 'm': message(n)});
      }
      await settled();
      final files = locator<MessageFilesService>();
      for (var i = 0; i < 200 && locator<ChatService>().messages('pm:$ben').any((m) => MessageFilesService.has(m) && files.at(m) == null); i++) {
        for (final m in locator<ChatService>().messages('pm:$ben')) {
          files.want(m);
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      for (final p in ['receipt', 'presence', 'typing']) {
        server.on('/chat-api/$p', (_) => {'ok': true});
      }
    });
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(theme: locator<ThemeService>().theme, navigatorKey: key, home: const ConversationView(roomId: 'pm:$ben')));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));

    Finder spot(int n) => find.byWidgetPredicate((w) => w is OcMediaSpot && w.id == id(n));
    final viewer = find.byType(MediaViewerView), flight = find.byKey(const Key('viewer-flight'));
    Future<void> settle() async {
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 25));
      }
    }

    expect(spot(56), findsOneWidget);
    final list = find.byType(ListView).first;
    double offset() => t.widget<ListView>(list).controller!.offset;
    final start = offset();
    await t.tap(spot(56));
    await t.pump();
    final a = nav.args.last as MediaViewerViewArguments;
    Future<void> open(String at) async {
      key.currentState!.push(PageRouteBuilder<void>(opaque: false, transitionDuration: OcMotion.flyOut, reverseTransitionDuration: OcMotion.flyBack, pageBuilder: (_, _, _) => MediaViewerView(gallery: a.gallery, start: at)));
      await settle();
    }

    await open(a.start);
    expect(offset(), start);   // (it is there already: nothing moves behind)
    expect(a.gallery.shots.map((s) => s.id).take(6), [for (final n in [56, 49, 42, 35, 28, 21]) id(n)]);
    expect(a.gallery.shots[2].video, isTrue);
    final gif = a.gallery.shots[3];
    expect([gif.url, gif.canSave, gif.caption], [startsWith('file:'), false, null]);

    Future<void> slide(double dx) async {
      await t.fling(find.byKey(const Key('viewer-page')), Offset(dx, 0), 1500);
      await settle();
    }

    for (final n in [49, 42, 35, 28]) {
      await slide(300);
      expect(spot(n), findsOneWidget, reason: '$n');
      final r = t.getRect(spot(n)), l = t.getRect(list);
      expect(r.top >= l.top - 1 && r.bottom <= l.bottom + 1, isTrue, reason: '$n: $r in $l');
    }
    expect(offset(), greaterThan(start + 800));
    // closing: into the place of the one on screen
    final to = t.getRect(spot(28));
    key.currentState!.pop();
    await t.pump();
    await t.pump(OcMotion.flyBack - const Duration(milliseconds: 2));
    final end = t.getRect(flight);
    expect((end.center - to.center).distance, lessThan(3));
    expect(end.width, closeTo(to.width, 3));
    await settle();
    expect(viewer, findsNothing);
    expect(spot(28), findsOneWidget);
    expect(t.widget<Opacity>(find.descendant(of: spot(28), matching: find.byType(Opacity)).first).opacity, 1);

    // and down again to the newer ones
    await open(id(28));
    for (final n in [35, 42, 49, 56]) {
      await slide(-300);
      expect(spot(n), findsOneWidget, reason: 'down to $n');
    }
    expect(offset(), lessThan(start + 400));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    expect(t.takeException(), isNull);
  });
}
