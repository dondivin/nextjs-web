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
        );
    api = OcApi(this.transport);
  }

  late final OcTransport transport;
  late final OcApi api;

  /// a file URL from the API: full, or relative to the API server
  String fileUrl(String url) => url.startsWith('/') ? OcEnv.apiBase + url : url;
}
