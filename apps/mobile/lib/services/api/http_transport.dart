import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../constants/oc_env.dart';
import '../../models/oc_error.dart';
import '../../models/oc_renew.dart';
import 'generated/api_client.g.dart';
import 'oc_watch.dart';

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
  Future<Map<String, Object?>> postForm(String path, Map<String, String> fields, Map<String, OcUpload> files) => _send(path, () => _form(path, fields, files), timeout: null);

  /// How long a file may stand still before the call is given up. A slow network is no reason: as long as bytes move, it goes
  /// on (a big file on a slow mobile network takes many minutes).
  static Duration quiet = const Duration(seconds: 60);

  /// a file goes in pieces this big, so that how far it is can be said
  static const _piece = 32 * 1024;

  /// The files (and fields) in pieces, as fast as the network takes them. An [OcWatchedUpload] is told how far it is, and stops
  /// the call when it is stopped.
  Future<http.Response> _form(String path, Map<String, String> fields, Map<String, OcUpload> files) async {
    final form = http.MultipartRequest('POST', uri(path))
      ..headers.addAll(headers())
      ..fields.addAll(fields);
    for (final e in files.entries) {
      form.files.add(http.MultipartFile.fromBytes(e.key, e.value.bytes, filename: e.value.filename, contentType: e.value.contentType == null ? null : http.MediaType.parse(e.value.contentType!)));
    }
    final watch = files.values.whereType<OcWatchedUpload>().firstOrNull?.watch;
    final body = form.finalize(), total = form.contentLength;
    return _watched(watch, form.url, (giveUp, alive) async {
      final req = http.AbortableStreamedRequest('POST', form.url, abortTrigger: giveUp)
        ..headers.addAll(form.headers)
        ..contentLength = total;
      var done = 0;
      Stream<List<int>> pieces() async* {
        await for (final chunk in body) {
          for (var i = 0; i < chunk.length; i += _piece) {
            final end = i + _piece < chunk.length ? i + _piece : chunk.length;
            yield chunk is Uint8List ? Uint8List.sublistView(chunk, i, end) : chunk.sublist(i, end);
            // (here again only once the network took it)
            done += end - i;
            alive();
            watch?.onBytes?.call(done, total);
          }
        }
      }

      final sending = _client.send(req);
      unawaited(req.sink.addStream(pieces()).then((_) => req.sink.close()).catchError((Object _) {}));   // (what goes wrong, [sending] says)
      return http.Response.fromStream(await sending);
    });
  }

  /// [work] is given up when [watch] is stopped (then [OcStopped] is thrown) or when nothing moved for [quiet]: it calls `alive`
  /// each time something does.
  static Future<T> _watched<T>(OcWatch? watch, Uri url, Future<T> Function(Future<void> giveUp, void Function() alive) work) async {
    if (watch?.isStopped ?? false) throw const OcStopped();
    final giveUp = Completer<void>();
    void end() {
      if (!giveUp.isCompleted) giveUp.complete();
    }

    Timer? still;
    void alive() {
      still?.cancel();
      still = Timer(quiet, end);
    }

    unawaited(watch?.stopped.then((_) => end()));
    alive();
    try {
      // (also when the client doesn't know how to give up)
      return await Future.any([work(giveUp.future, alive), giveUp.future.then((_) => throw http.RequestAbortedException(url))]);
    } catch (_) {
      if (watch?.isStopped ?? false) throw const OcStopped();
      rethrow;
    } finally {
      still?.cancel();
    }
  }

  /// The bytes at [url], followed by [watch]; [size]: how many there should be, when the server doesn't say. [headers]: my
  /// sign-in, only for our own server (ApiService.fileHeaders).
  /// what the app says it is to the servers of others (a map service refuses who doesn't)
  static const agent = 'TalkBie (com.talkbie.app)';

  static Future<Uint8List> download(String url, {OcWatch? watch, int size = 0, http.Client? client, Map<String, String> headers = const {}}) async {
    final at = Uri.parse(url), c = client ?? http.Client();
    try {
      return await _watched(watch, at, (giveUp, alive) async {
        final res = await c.send(http.AbortableRequest('GET', at, abortTrigger: giveUp)..headers.addAll({'user-agent': agent, ...headers}));
        if (res.statusCode != 200) throw http.ClientException('download failed (${res.statusCode})', at);
        final out = BytesBuilder(copy: false), total = res.contentLength ?? size;
        await for (final chunk in res.stream) {
          out.add(chunk);
          alive();
          watch?.onBytes?.call(out.length, total);
        }
        return out.takeBytes();
      });
    } finally {
      if (client == null) c.close();
    }
  }

  /// how long an answer of [bytes] may take: the usual wait, and 1 s more per 25 KB (a slow mobile network)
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

  Future<Map<String, Object?>> _send(String path, Future<http.Response> Function() call, {bool again = false, Duration? timeout = OcEnv.callTimeout}) async {
    final hadToken = token() != null && !_isRenew(path);
    http.Response res;
    try {
      res = timeout == null ? await call() : await call().timeout(timeout);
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
