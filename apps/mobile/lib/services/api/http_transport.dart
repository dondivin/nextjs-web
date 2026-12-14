import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../constants/oc_env.dart';
import '../../models/oc_error.dart';
import 'generated/api_client.g.dart';

/// The one way calls reach the API (the generated OcApi runs over it). It adds to every call:
///  - the base URL (OcEnv.apiBase),
///  - `Authorization: JWT <token>` when signed in, `x-oc-locale`, and `x-oc-client: app` on sign-in calls,
/// and turns an answer `{ error }` (status ≠ 200), a timeout or no network into an [OcError].
class OcHttpTransport implements OcTransport {
  OcHttpTransport({required this.baseUrl, required this.token, required this.locale, http.Client? client, this.onSignedOut})
      : _client = client ?? http.Client();

  final String baseUrl;

  /// the sign-in token now (null = signed out)
  final String? Function() token;

  /// the language of the server's texts and errors now
  final String Function() locale;

  /// called when the server says the sign-in is no longer valid (401 on a call made with a token)
  final void Function()? onSignedOut;

  final http.Client _client;

  Map<String, String> headers({bool app = false, bool json = false}) {
    final t = token();
    return {
      'x-oc-locale': locale(),
      'x-oc-client': 'app',   // harmless on every call; needed on sign-in calls to get the token
      if (t != null) 'authorization': 'JWT $t',
      if (json) 'content-type': 'application/json',
      'accept': 'application/json',
    };
  }

  Uri uri(String path, [Map<String, String>? query]) => Uri.parse(baseUrl + path).replace(queryParameters: query == null || query.isEmpty ? null : query);

  @override
  Future<Map<String, Object?>> postJson(String path, Map<String, Object?> body, {bool app = false}) =>
      _send(path, () => _client.post(uri(path), headers: headers(app: app, json: true), body: jsonEncode(body)));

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
      });

  Future<Map<String, Object?>> _send(String path, Future<http.Response> Function() call) async {
    final hadToken = token() != null;
    http.Response res;
    try {
      res = await call().timeout(OcEnv.callTimeout);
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
    if (res.statusCode == 401 && hadToken) onSignedOut?.call();
    final message = body is Map && body['error'] is String ? body['error'] as String : null;
    throw OcError(status: res.statusCode == 200 ? 500 : res.statusCode, message: message, path: path);
  }

  void close() => _client.close();
}
