import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:stacked/stacked.dart';

import '../app/app.locator.dart';
import '../utils/format.dart';
import '../constants/oc_env.dart';
import '../constants/oc_storage_keys.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'logger_service.dart';
import 'storage_service.dart';

/// The server's configuration for one language (GET /chat-api/config, docs/CHAT-MOBILE-API.md §3.1): every UI text,
/// the chat settings, house rules, stickers, wallpapers, the board's matches, languages, notification services.
/// The last copy is kept on the phone, so the app can start offline. Every text on screen goes through [t].
class ConfigService with ListenableServiceMixin {
  ConfigService() {
    listenToReactiveValues([_config, _locale]);
  }

  final _storage = locator<StorageService>();
  final _log = locator<LoggerService>();

  final _config = ReactiveValue<ApiConfig?>(null);
  final _locale = ReactiveValue<String>('en');

  ApiConfig? get config => _config.value;

  /// the language the server answers in (header x-oc-locale)
  String get locale => _locale.value;

  /// The privacy policy on the website, in the app's language. Always there: both stores ask for a way to it in the app.
  Uri get privacyUrl {
    final site = config?.siteUrl;
    return Uri.parse('${site == null || site.isEmpty ? OcEnv.productionSite : site}/$locale/privacy');
  }

  /// the language picked in the app, else the phone's
  String get wantedLocale => _storage.read(OcStorageKeys.locale) ?? PlatformDispatcher.instance.locale.languageCode;

  /// Load the configuration (on start and when the language changes). Falls back to the copy on the phone when the
  /// server can't be reached; throws when there is neither.
  Future<ApiConfig> load({String? locale}) async {
    final want = locale ?? wantedLocale;
    _locale.value = want;
    try {
      final c = await locator<ApiService>().api.config(locale: want);
      _locale.value = c.locale;   // an unknown language gives the default one
      await _storage.write(OcStorageKeys.config + c.locale, jsonEncode(c.toJson()));
      if (locale != null) await _storage.write(OcStorageKeys.locale, c.locale);
      _fetchedAt = DateTime.now();
      return _use(c);
    } catch (e) {
      final kept = _storage.read(OcStorageKeys.config + want);
      if (kept == null) rethrow;
      _log.warn('config: offline, using the copy on the phone', e);
      return _use(ApiConfig.fromJson(jsonDecode(kept) as Map<String, Object?>));
    }
  }

  ApiConfig _use(ApiConfig c) {
    final months = (c.strings['time.months'] ?? '').split('|');
    if (months.length == 12) OcFormat.months = months;
    return _config.value = c;
  }

  DateTime? _fetchedAt;

  /// The app is back on screen: what the team changed meanwhile (texts, wallpapers, the Navy theme) comes without a new
  /// start. At most every [refreshAfter]; what is here stays when the server can't be reached.
  Future<void> refresh() async {
    final last = _fetchedAt;
    if (last == null || DateTime.now().difference(last) < refreshAfter) return;
    _fetchedAt = DateTime.now();
    try {
      await load();
    } catch (e) {
      _log.warn('config: not refreshed', e);
    }
  }

  static Duration refreshAfter = const Duration(minutes: 15);

  /// Use the copy kept on the phone right away (before the network answers), so the first screen has its texts.
  /// Returns false when there is none (first start).
  bool useKept() {
    final kept = _storage.read(OcStorageKeys.config + wantedLocale);
    if (kept == null) return false;
    try {
      _use(ApiConfig.fromJson(jsonDecode(kept) as Map<String, Object?>));
      _locale.value = _config.value!.locale;
      return true;
    } catch (e) {
      _log.warn('config: kept copy unreadable', e);
      return false;
    }
  }

  /// the server has this text (false before the first configuration)
  bool has(String key) => config?.strings.containsKey(key) ?? false;

  /// A text in the current language: `t('chat.title')`, `t('chat.err.tooLong', {'n': 400})`. Unknown key → the key
  /// itself (easy to spot). Markup (**bold**, __em__) is removed: use [rich] for styled text.
  String t(String key, [Map<String, Object> vars = const {}]) => _fill(plain(config?.strings[key] ?? key), vars, (v) => v);

  /// A text about a group or a channel. They have their own words (members join a group, a channel has followers): the
  /// twin `key.channel` is what a channel says, where there is one. (the server and the website: packages/shared/room-key.ts)
  String roomText(ApiGroupKind? kind, String key, [Map<String, Object> vars = const {}]) => t(kind == ApiGroupKind.channel && has('$key.channel') ? '$key.channel' : key, vars);

  /// the text with its markup kept
  String raw(String key, [Map<String, Object> vars = const {}]) {
    // (`**` in a name isn't bold: something that isn't seen goes between the two)
    return _fill(config?.strings[key] ?? key, vars, (v) => v.replaceAll('**', '*\u2060*').replaceAll('__', '_\u2060_'));
  }

  /// what goes into a text (a name, an address, a message) is kept as it is, whatever is written in it
  static String _fill(String s, Map<String, Object> vars, String Function(String) as) =>
      vars.isEmpty ? s : s.replaceAllMapped(_hole, (m) => vars.containsKey(m[1]) ? as('${vars[m[1]]}') : m[0]!);
  static final _hole = RegExp(r'\{(\w+)\}');

  static String plain(String s) => s.replaceAll('**', '').replaceAll('__', '');
}
