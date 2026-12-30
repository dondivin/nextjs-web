import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app/app.locator.dart';
import '../models/gif.dart';
import '../models/oc_error.dart';
import 'config_service.dart';

/// a page of GIFs; [more]: there is a next one
typedef OcGifPage = ({List<OcGif> gifs, bool more});

/// GIFs to pick, from KLIPY (docs.klipy.com). This phone asks KLIPY itself, as its rules want, with the key the server gives
/// (`config.gifs`): KLIPY gets the words searched and this phone's internet address, as any website does; never who I am, who
/// I write to or what is said. Nothing is kept on the phone.
class GifService {
  GifService({http.Client Function()? client}) : _newClient = client ?? http.Client.new;

  final http.Client Function() _newClient;
  late final http.Client _client = _newClient();

  static const _host = 'api.klipy.com', _wait = Duration(seconds: 12), _perPage = 24;

  ConfigService get _config => locator<ConfigService>();
  String? get _key => _config.config?.gifs?.key;

  /// there are GIFs here (the server has a key)
  bool get on => _key?.isNotEmpty ?? false;

  /// the GIFs of the moment
  Future<OcGifPage> trending({int page = 1}) => _ask('trending', page, const {});
  Future<OcGifPage> search(String q, {int page = 1}) => _ask('search', page, {'q': q});

  /// KLIPY wants a country with the language; without a known one it answers in English
  static const _locales = {'en': 'en_US', 'fr': 'fr_FR'};

  Future<OcGifPage> _ask(String what, int page, Map<String, String> more) async {
    final key = _key;
    if (key == null) return (gifs: const <OcGif>[], more: false);
    final url = Uri.https(_host, '/api/v1/$key/gifs/$what', {
      ...more,
      'page': '$page',
      'per_page': '$_perPage',
      'locale': ?_locales[_config.config?.locale],
      'content_filter': 'high',
      'format_filter': 'webp,gif',
    });
    final Object? body;
    try {
      final r = await _client.get(url, headers: const {'accept': 'application/json'}).timeout(_wait);
      if (r.statusCode == 429) throw OcError(status: 429, message: _config.t('gif.err.busy'));
      if (r.statusCode != 200) throw OcError(status: r.statusCode, message: _config.t('gif.err.load'));
      body = jsonDecode(utf8.decode(r.bodyBytes));
    } on OcError {
      rethrow;
    } catch (_) {
      // (never the address in a log: the key is in it)
      throw OcError(status: 0, message: _config.t('gif.err.load'));
    }
    final data = body is Map ? body['data'] : null, list = data is Map ? data['data'] : null;
    if (list is! List) throw OcError(status: 0, message: _config.t('gif.err.load'));
    return (gifs: [for (final x in list) ?OcGif.klipy(x)], more: (data as Map)['has_next'] == true);
  }
}
