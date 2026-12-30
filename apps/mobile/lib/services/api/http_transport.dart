import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../constants/oc_env.dart';
import '../../models/oc_error.dart';
import '../../models/oc_renew.dart';
import 'generated/api_client.g.dart';

/// The one way calls reach the API (the generated OcApi runs over it). It adds to every call:
///  - the base URL (OcEnv.apiBase),
///  - `Authorization: JWT <token>` when signed in, `x-oc-locale`, and `x-oc-client: app` on sign-in calls,
/// and turns an answer `{ error }` (status ≠ 200), a timeout or no network into an [OcError].
class OcHttpTransport implements OcTransport {
  OcHttpTransport({required this.baseUrl, required this.token, required this.locale, http.Client? client, this.onSignedOut, this.onUnauthorized})
      : _client = client ?? http.Client();

  final String baseUrl;

  /// the sign-in token now (null = signed out)
  final String? Function() token;

  /// the language of the server's texts and errors now
  final String Function() locale;

  /// called when the server says the sign-in is no longer valid (401 on a call made with a token)
  final void Function()? onSignedOut;

  /// asked first when the server says 401 on a call made with a token: a new token (the phone's key) means the call is
  /// made again once; [OcRenew.revoked] ends the sign-in; [OcRenew.unknown] only fails the call
  final Future<OcRenew> Function()? onUnauthorized;

  final http.Client _client;

  Map<String, String> headers({bool app = false, bool json = false, bool bare = false}) {
    final t = token();
    return {
      'x-oc-locale': locale(),
      'x-oc-client': 'app',   // harmless on every call; needed on sign-in calls to get the token
      if (t != null && !bare) 'authorization': 'JWT $t',
      if (json) 'content-type': 'application/json',
      'accept': 'application/json',
    };
  }

  Uri uri(String path, [Map<String, String>? query]) => Uri.parse(baseUrl + path).replace(queryParameters: query == null || query.isEmpty ? null : query);

  @override
  Future<Map<String, Object?>> postJson(String path, Map<String, Object?> body, {bool app = false}) =>
      _send(path, () => _client.post(uri(path), headers: headers(app: app, json: true, bare: _isRenew(path)), body: jsonEncode(body)));

  @override
  Future<Map<String, Object?>> get(String path, Map<String, String> query) => _send(path, () => _client.get(uri(path, query), headers: headers()));

  @override
  Future<Map<String, Object?>> postForm(String path, Map<String, String> fields, Map<String, OcUpload> files) => _send(path, () async {
        final req = http.MultipartRequest('POST', uri(path))
          ..headers.addAll(headers())
          ..fields.addAll(fields);
        for (final e in files.entries) {
          req.files.add(http.MultipartFile.fromBytes(e.key, e.value.bytes, filename: e.value.filename, contentType: e.value.contentType == null ? null : http.MediaType.parse(e.value.contentType!)));
        }
        return http.Response.fromStream(await _client.send(req));
      }, timeout: timeoutFor([for (final f in files.values) f.bytes.length].fold(0, (a, b) => a + b)));

  /// how long a call that carries [bytes] may take: the usual wait, and 1 s more per 25 KB (a slow mobile network)
  static Duration timeoutFor(int bytes) => OcEnv.callTimeout + Duration(seconds: bytes ~/ (25 * 1024));

  /// The bytes of a file only I may download (my encrypted backup): with my sign-in, and always from the API's own
  /// address ([url]'s path), so the token never goes anywhere else. [size]: what is expected (sets the wait).
  Future<Uint8List> getFile(String url, {int size = 0}) async {
    final path = Uri.parse(url).path;
    late final Uint8List out;
    await _send(path, () async {
      final res = await _client.get(uri(path), headers: headers());
      if (res.statusCode != 200) return res;
      out = res.bodyBytes;
      return http.Response('{}', 200);
    }, timeout: timeoutFor(size));
    return out;
  }

  /// the call that asks for a new token: no token sent, and its 401 is its own answer (it never starts a renewal)
  static bool _isRenew(String path) => path.endsWith('/session-renew');

  Future<Map<String, Object?>> _send(String path, Future<http.Response> Function() call, {bool again = false, Duration timeout = OcEnv.callTimeout}) async {
    final hadToken = token() != null && !_isRenew(path);
    http.Response res;
    try {
      res = await call().timeout(timeout);
    } on TimeoutException {
      throw OcError(status: 0, path: path);
    } on SocketException {
      throw OcError(status: 0, path: path);
    } on http.ClientException {
      throw OcError(status: 0, path: path);
    }
    Object? body;
    try {
      body = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      body = null;
    }
    if (res.statusCode == 200 && body is Map<String, Object?>) return body;
    if (res.statusCode == 401 && hadToken) {
      final renew = again || onUnauthorized == null ? OcRenew.revoked : await onUnauthorized!();
      if (renew == OcRenew.renewed) return _send(path, call, again: true, timeout: timeout);
      if (renew == OcRenew.revoked) onSignedOut?.call();
    }
    final message = body is Map && body['error'] is String ? body['error'] as String : null;
    throw OcError(status: res.statusCode == 200 ? 500 : res.statusCode, message: message, path: path);
  }

  void close() => _client.close();
}
