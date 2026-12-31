import 'dart:typed_data';

import '../app/app.locator.dart';
import '../constants/oc_env.dart';
import 'api/generated/api_client.g.dart';
import 'api/http_transport.dart';
import 'api/oc_watch.dart';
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

  /// What a file of our own server is asked with: my sign-in. A picture of a private chat or of a group only its members see
  /// is refused without it. Nothing for any other address: the sign-in never goes to someone else's server.
  Map<String, String> fileHeaders(String url) {
    final token = locator<SessionService>().token, at = Uri.tryParse(url), own = Uri.parse(OcEnv.apiBase);
    if (token == null || at == null || at.scheme != own.scheme || at.host != own.host || at.port != own.port) return const {};
    return {'authorization': 'JWT $token', 'x-oc-client': 'app'};
  }

  /// the bytes of a file (an encrypted attachment), followed by [watch]; tests replace it
  late Future<Uint8List> Function(String url, {OcWatch? watch}) download = (url, {watch}) => OcHttpTransport.download(url, watch: watch, headers: fileHeaders(url));

  /// the bytes of a file only I may download, with my sign-in (my encrypted backup); tests replace it
  late Future<Uint8List> Function(String url, {int size}) downloadMine = (url, {int size = 0}) => (transport as OcHttpTransport).getFile(url, size: size);
}
 