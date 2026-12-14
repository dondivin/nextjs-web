import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show RouteTransitionsBuilder, Widget;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/models/oc_error.dart';
import 'package:oddsclub/services/api/generated/api_client.g.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/api_service.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/live_service.dart';
import 'package:oddsclub/services/break_service.dart';
import 'package:oddsclub/services/match_service.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/ui/widgets/common/oc_message_menu.dart';
import 'package:oddsclub/services/room_service.dart';
import 'package:oddsclub/services/logger_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/services/start_service.dart';
import 'package:oddsclub/services/storage_service.dart';
import 'package:oddsclub/services/theme_service.dart';
import 'package:oddsclub/services/toast_service.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stacked_services/stacked_services.dart';

/// A server in memory: `server.on('/chat-api/login', (body) => {...})`; a handler may throw an [OcError].
/// Every call is recorded in [calls] (path and body).
class FakeServer implements OcTransport {
  final handlers = <String, Map<String, Object?> Function(Map<String, Object?> body)>{};
  final calls = <(String, Map<String, Object?>)>[];

  void on(String path, Map<String, Object?> Function(Map<String, Object?> body) answer) => handlers[path] = answer;

  /// an `{ error }` answer, as the server sends it
  void fail(String path, int status, String message) => on(path, (_) => throw OcError(status: status, message: message, path: path));

  List<String> get paths => [for (final c in calls) c.$1];

  Map<String, Object?> _answer(String path, Map<String, Object?> body) {
    calls.add((path, body));
    final h = handlers[path];
    if (h == null) throw OcError(status: 404, message: 'no fake for $path', path: path);
    return h(body);
  }

  @override
  Future<Map<String, Object?>> postJson(String path, Map<String, Object?> body, {bool app = false}) async => _answer(path, body);

  @override
  Future<Map<String, Object?>> get(String path, Map<String, String> query) async => _answer(path, query);

  @override
  Future<Map<String, Object?>> postForm(String path, Map<String, String> fields, Map<String, OcUpload> files) async => _answer(path, fields);
}

/// The pop-up menu without a screen: records what was offered and answers with [next] (null = closed).
class FakeMenus extends MenuService {
  final shown = <({String? title, List<OcMenuAction> actions})>[];
  String? next;

  @override
  Future<String?> show({String? title, String? description, Widget? preview, OcMenuAlign align = OcMenuAlign.center, required List<OcMenuAction> actions, String closeLabel = 'Close'}) async {
    shown.add((title: title, actions: actions));
    final n = next;
    next = null;
    return n;
  }
}

/// Navigation that only records where the app went.
class FakeNavigation extends NavigationService {
  final log = <String>[];
  final args = <Object?>[];

  void _go(String how, String route, Object? arguments) {
    log.add('$how $route');
    args.add(arguments);
  }

  String? get last => log.isEmpty ? null : log.last;

  @override
  Future<T?>? navigateTo<T>(String routeName, {dynamic arguments, int? id, bool preventDuplicates = true, Map<String, String>? parameters, RouteTransitionsBuilder? transition}) {
    _go('push', routeName, arguments);
    return Future.value();
  }

  @override
  Future<T?>? replaceWith<T>(String routeName, {dynamic arguments, int? id, bool preventDuplicates = true, Map<String, String>? parameters, RouteTransitionsBuilder? transition}) {
    _go('replace', routeName, arguments);
    return Future.value();
  }

  @override
  Future<T?>? clearStackAndShow<T>(String routeName, {dynamic arguments, int? id, Map<String, String>? parameters}) {
    _go('clear', routeName, arguments);
    return Future.value();
  }

  @override
  bool back<T>({dynamic result, int? id}) {
    log.add('back $result');
    return true;
  }
}

/// The stream, without a network: counts starts; tests push events with [emit].
class FakeLive extends LiveService {
  int starts = 0, restarts = 0, stops = 0;
  final _out = StreamController<ApiStreamEvent>.broadcast(sync: true);

  @override
  Stream<ApiStreamEvent> get events => _out.stream;

  /// an event as the server sends it (JSON)
  void emit(Map<String, Object?> json) => _out.add(ApiStreamEvent.fromJson(json));

  @override
  void start() => starts++;

  @override
  void restart() => restarts++;

  @override
  void stop() => stops++;
}

Map<String, Object?> fixture(String name) => jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, Object?>;

/// Every service of the app, real except the server, navigation and stream. [secrets]: what the keychain holds.
Future<({FakeServer server, FakeNavigation nav, FakeLive live})> setUpServices({Map<String, String> secrets = const {}, bool config = true}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  OcType.useGoogleFonts = false;
  await locator.reset();
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues(Map.of(secrets));
  final server = FakeServer(), nav = FakeNavigation();
  if (config) server.on('/chat-api/config', (_) => fixture('config_en.json'));
  final storage = StorageService();
  await storage.init();
  locator
    ..registerSingleton<StorageService>(storage)
    ..registerSingleton<LoggerService>(LoggerService())
    ..registerSingleton<NavigationService>(nav)
    ..registerLazySingleton(() => DialogService())
    ..registerSingleton<ApiService>(ApiService(transport: server))
    ..registerLazySingleton(() => SessionService())
    ..registerLazySingleton(() => ConfigService())
    ..registerLazySingleton(() => ThemeService())
    ..registerLazySingleton(() => ToastService())
    ..registerLazySingleton(() => StartService())
    ..registerLazySingleton(() => ChatService())
    ..registerLazySingleton(() => RoomService())
    ..registerLazySingleton(() => MatchService())
    ..registerLazySingleton(() => BreakService())
    ..registerLazySingleton<MenuService>(() => FakeMenus());
  final live = FakeLive();
  locator.registerSingleton<LiveService>(live);
  return (server: server, nav: nav, live: live);
}

/// a signed-in answer of login / signup / reset
Map<String, Object?> session(String name) => {'ok': true, 'name': name, 'token': 'tok-$name', 'exp': DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/ 1000};
