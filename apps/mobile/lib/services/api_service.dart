import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../app/app.locator.dart';
import '../constants/oc_env.dart';
import 'api/generated/api_client.g.dart';
import 'api/http_transport.dart';
import 'config_service.dart';
import 'session_service.dart';

/// The API client, made once: every call of the server is a method of [api] (generated from the API description,
/// lib/services/api/generated/). Services call it; views never do.
class ApiService {
  ApiService({OcTransport? transport}) {
    this.transport = transport ??
        OcHttpTransport(
          baseUrl: OcEnv.apiBase,
          token: () => locator<SessionService>().token,
          locale: () => locator<ConfigService>().locale,
          onSignedOut: () => locator<SessionService>().ended(byServer: true),
          onUnauthorized: () => locator<SessionService>().renew(),
        );
    api = OcApi(this.transport);
  }

  late final OcTransport transport;
  late final OcApi api;

  /// a file URL from the API: full, or relative to the API server (a file on the phone stays as it is)
  String fileUrl(String url) => url.startsWith('/') ? OcEnv.apiBase + url : url;

  /// the bytes of a file (an encrypted attachment); tests replace it
  Future<Uint8List> Function(String url) download = (url) async {
    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) throw http.ClientException('download failed (${res.statusCode})', Uri.parse(url));
    return res.bodyBytes;
  };

  /// the bytes of a file only I may download, with my sign-in (my encrypted backup); tests replace it
  late Future<Uint8List> Function(String url, {int size}) downloadMine = (url, {int size = 0}) => (transport as OcHttpTransport).getFile(url, size: size);
}
 