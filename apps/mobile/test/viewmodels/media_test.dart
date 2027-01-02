import 'dart:typed_data';
import 'package:talkbie/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/menu_service.dart';
import 'package:talkbie/services/permission_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/permission/permission_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const ben = '6b1e9be452f3730f6bbe9bf2';

Future<({FakeServer server, FakeNavigation nav, FakeLive live})> member() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  locator<ChatService>().attach();
  s.live.emit(fixture('hello_member.json'));
  await settled();
  s.server.on('/chat-api/receipt', (_) => {'ok': true});
  s.server.on('/chat-api/presence', (_) => {'ok': true});
  s.server.on('/chat-api/image', (_) => {'id': '6b1e9c1c968bc6553d7416aa'});
  s.server.on('/chat-api/voice', (_) => {'id': '6b1e9c1c968bc6553d7416bb'});
  return (server: s.server, nav: s.nav, live: s.live);
}

/// a 2×1 PNG
final png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 2, 0, 0, 0, 1, 8, 6, 0, 0, 0];

void main() {
  test('C6 + → Photo library → the editor: the photo shows at once and is uploaded with the caption', () async {
    final x = await member();
    final media = locator<MediaService>() as FakeMedia;
    final photo = OcPickedPhoto(upload: OcUpload(bytes: png, filename: 'a.png', contentType: 'image/png'), width: 2, height: 1);
    media.nextPhotos = [photo];
    (locator<MenuService>() as FakeMenus).next = 'library';
    // (one photo opens the editor; it gives back the photo and the caption)
    x.nav.results[Routes.photoEditorView] = (photo: photo, caption: 'View from the gate', once: false);
    final m = ConversationViewModel(roomId: 'lounge');
    m.text.text = 'View from the gate';
    await m.attach();
    expect(x.server.calls.last.$1, '/chat-api/image');
    expect(x.server.calls.last.$2['text'], 'View from the gate');
    expect(x.server.calls.last.$2['room'], 'lounge');
    final sent = locator<ChatService>().messages('lounge').last;
    expect(sent.image, isNotNull);
    expect(sent.image!.thumb, startsWith('data:image/png;base64,'));
    expect(m.text.text, isEmpty);
    m.dispose();
  });

  test('C6 camera: blocked → the denied page, nothing taken', () async {
    final x = await member();
    (locator<PermissionService>() as FakePermissions).states[OcPermission.camera] = OcPermissionState.blocked;
    (locator<MediaService>() as FakeMedia).nextPhoto = OcPickedPhoto(upload: OcUpload(bytes: png, filename: 'a.png'), width: 2, height: 1);
    (locator<MenuService>() as FakeMenus).next = 'camera';
    final m = ConversationViewModel(roomId: 'lounge');
    await m.attach();
    expect(x.server.paths, isNot(contains('/chat-api/image')));
    m.dispose();
  });

  test('J6 the flow: asked once with the primer, then the phone asks', () async {
    await member();
    final perms = locator<PermissionService>() as FakePermissions;
    var pages = <String>[];
    final flow = PermissionFlow(service: perms, showPage: (k, denied) async {
      pages.add('${k.name}${denied ? ' denied' : ''}');
      return true;
    });
    perms.states[OcPermission.microphone] = OcPermissionState.ask;
    expect(await flow.ensure(OcPermission.microphone), isTrue);
    expect(pages, ['microphone']);
    await flow.ensure(OcPermission.microphone);
    expect(pages, ['microphone'], reason: 'the primer once; then the phone asks');
    expect(perms.asked, [OcPermission.microphone]);
    perms.states[OcPermission.camera] = OcPermissionState.blocked;
    expect(await flow.ensure(OcPermission.camera), isFalse);
    expect(pages.last, 'camera denied');
  });

  test('C5 record → send: the voice message with its length and waveform; play it; Save to phone in the viewer', () async {
    final x = await member();
    final media = locator<MediaService>() as FakeMedia;
    final m = ConversationViewModel(roomId: 'lounge');
    expect(m.canVoice, isTrue);
    await m.startRecording();
    expect(m.recording, isTrue);
    media.nextRecording = OcRecording(upload: const OcUpload(bytes: [1, 2, 3], filename: 'voice.m4a', contentType: 'audio/mp4'), seconds: 3.2, peaks: const [10, 80, 40]);
    await m.sendRecording();
    expect(x.server.calls.last.$1, '/chat-api/voice');
    expect(x.server.calls.last.$2, containsPair('duration', '3.2'));
    expect(x.server.calls.last.$2, containsPair('peaks', '[10,80,40]'));
    expect(m.recording, isFalse);

    locator<ApiService>().download = (url, {watch}) async => Uint8List.fromList([1, 2, 3]);
    x.live.emit({'type': 'msg', 'm': {'id': 'v9', 'by': ben, 'text': '', 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'lounge', 'reply': null, 'reactions': <String, Object?>{},
      'voice': {'url': '/v.m4a', 'dur': 4.0, 'peaks': [10, 50]}}});
    await settled();
    final v = locator<ChatService>().messages('lounge').firstWhere((e) => e.id == 'v9');
    await m.playVoice(v);
    expect(m.isPlaying(v), isTrue);
    expect(media.played.single, allOf(startsWith('file:'), endsWith('.m4a')), reason: 'downloaded first, then played from the phone');
    m.dispose();
  });

  testWidgets('the recording bar, the mic, and both permission pages build in every style', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(member);
    Future<void> show(Widget s, OcStyle style) async {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
        child: MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, style), home: s),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '${s.runtimeType} ${style.id}');
    }

    for (final style in OcStyle.values) {
      await show(const PermissionView(kind: OcPermission.notifications), style);
      await show(const PermissionView(kind: OcPermission.microphone, denied: true), style);
    }
    await show(const ConversationView(roomId: 'lounge'), OcStyle.values.first);
    expect(find.byKey(const Key('composer-mic')), findsOneWidget);
    await tester.tap(find.byKey(const Key('composer-mic')));
    await tester.pump();
    expect(find.byType(OcRecordingBar), findsOneWidget);
    await tester.tap(find.byKey(const Key('recording-cancel')));
    await tester.pump();
    expect(find.byType(OcRecordingBar), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
