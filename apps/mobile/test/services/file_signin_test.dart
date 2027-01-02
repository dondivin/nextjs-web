// A photo or a voice message of a private chat, or of a group only its members see, is refused by the server without my
// sign-in: it stayed blurred, or silent. And the sign-in never goes to someone else's server (a GIF's, a link's).
import 'dart:io';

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
    expect(OcMediaSource.image(own), isA<OcKeptPicture>(), reason: 'kept on the phone, asked for with my sign-in');

    http.BaseRequest? asked;
    await OcHttpTransport.download(own, headers: api.fileHeaders(own), client: MockClient((r) async {
      asked = r;
      return http.Response.bytes([1], 200);
    }));
    expect(asked!.headers['authorization'], 'JWT t1');
  });

  test('no photo, video, voice message or document is ever shown straight from its web address', () {
    // what may: flags, the team's wallpapers and club logos, the sticker in the photo editor, and GIFs while one is picked
    const public = {'language_view.dart', 'wall_picker.dart', 'oc_edit_picture.dart', 'oc_gif.dart', 'oc_match_card.dart'};
    final own = {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && RegExp(r'Image\.network\(|NetworkImage\(|networkUrl\(|http\.get\(').hasMatch(f.readAsStringSync())) f.uri.pathSegments.last,
    };
    expect(own.difference(public), isEmpty, reason: 'download it first: MessageFilesService, StoryService.bring, or OcKeptPicture');
  });
}
