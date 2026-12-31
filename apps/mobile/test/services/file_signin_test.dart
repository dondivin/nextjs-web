// A photo or a voice message of a private chat, or of a group only its members see, is refused by the server without my
// sign-in: it stayed blurred, or silent. And the sign-in never goes to someone else's server (a GIF's, a link's).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_env.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/api/http_transport.dart';
import 'package:talkbie/services/api_service.dart';
import 'package:talkbie/services/picture_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/ui/common/oc_media_source.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/oc_test_services.dart';

void main() {
  test('a file of our own server is asked with my sign-in, any other address never', () async {
    await setUpServices(secrets: {OcStorageKeys.token: 't1', OcStorageKeys.name: 'Ana Test'});
    await locator<SessionService>().restore();
    final api = locator<ApiService>(), own = api.fileUrl('/api/chat-images/file/a.webp');
    expect(api.fileHeaders(own), {'authorization': 'JWT t1', 'x-oc-client': 'app'});
    final base = Uri.parse(OcEnv.apiBase);
    for (final other in ['https://media.klipy.com/a.gif', '${base.scheme}://${base.host}.evil.test/a.webp', '${base.scheme}://x@evil.test/${base.host}', 'http://${base.host}:81/a.webp', 'file:///a.webp']) {
      expect(api.fileHeaders(other), isEmpty, reason: other);
    }
    expect((OcMediaSource.image(own) as NetworkImage).headers, containsPair('authorization', 'JWT t1'));
    expect((OcMediaSource.image('https://media.klipy.com/a.gif') as NetworkImage).headers, isEmpty);

    http.BaseRequest? asked;
    await OcHttpTransport.download(own, headers: api.fileHeaders(own), client: MockClient((r) async {
      asked = r;
      return http.Response.bytes([1], 200);
    }));
    expect(asked!.headers['authorization'], 'JWT t1');
  });

  test('a voice message is kept with its ending, so that a player knows what it is', () async {
    await setUpServices();
    locator<PictureService>().download = (_) async => Uint8List.fromList([1, 2, 3]);
    expect((await locator<PictureService>().file('https://x.test/api/chat-voice/file/v.m4a?x=1')).path, endsWith('.m4a'));
  });

  test('every picture of a chat goes through the shared source (only public ones load by themselves)', () {
    // flags, the team's wallpapers, stickers, GIFs of KLIPY, club logos; and the photo of a bubble, which adds the headers
    const public = {'language_view.dart', 'wall_picker.dart', 'oc_edit_picture.dart', 'oc_gif.dart', 'oc_match_card.dart', 'oc_sticker.dart', 'oc_message_parts.dart', 'oc_media_source.dart'};
    final own = {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && RegExp(r'Image\.network\(|NetworkImage\(|http\.get\(').hasMatch(f.readAsStringSync())) f.uri.pathSegments.last,
    };
    expect(own.difference(public), isEmpty);
    expect(File('lib/ui/widgets/common/oc_message_parts.dart').readAsStringSync(), contains('headers: OcMediaSource.headers(url)'));
  });
}
