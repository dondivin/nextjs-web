import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Animation, BuildContext, Color, GlobalKey, NavigatorState, Rect, RoutePredicate, RouteSettings, RouteTransitionsBuilder, Widget;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/constants/oc_features.dart';
import 'package:talkbie/services/transfer_service.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/models/gif.dart';
import 'package:talkbie/services/emoji_service.dart';
import 'package:talkbie/services/gif_service.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/api/generated/api_client.g.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/api_service.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/live_service.dart';
import 'package:talkbie/services/app_lock_service.dart';
import 'package:talkbie/services/backup_service.dart';
import 'package:talkbie/models/place.dart';
import 'package:talkbie/services/phone_lock.dart';
import 'package:talkbie/services/picture_service.dart';
import 'package:talkbie/services/place_service.dart';
import 'package:talkbie/services/break_service.dart';
import 'package:talkbie/services/match_service.dart';
import 'package:talkbie/services/data_service.dart';
import 'package:talkbie/services/space_service.dart';
import 'package:talkbie/services/deep_link_service.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/device_key_service.dart';
import 'package:talkbie/services/device_service.dart';
import 'package:talkbie/services/devices_service.dart';
import 'package:talkbie/services/e2ee_service.dart';
import 'package:talkbie/services/expiry_service.dart';
import 'package:talkbie/services/message_files_service.dart';
import 'package:talkbie/services/room_marks_service.dart';
import 'package:talkbie/services/saved_service.dart';
import 'package:talkbie/services/security_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/sync_service.dart';
import 'package:talkbie/services/media_service.dart';
import 'package:talkbie/services/menu_service.dart';
import 'package:talkbie/services/permission_service.dart';
import 'package:talkbie/ui/widgets/common/oc_message_menu.dart';
import 'package:talkbie/services/room_service.dart';
import 'package:talkbie/services/logger_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/start_service.dart';
import 'package:talkbie/services/storage_service.dart';
import 'package:talkbie/services/call_service.dart';
import 'package:talkbie/services/group_call_service.dart';
import 'package:talkbie/services/notice_service.dart';
import 'package:talkbie/services/push_service.dart';
import 'package:talkbie/services/share_service.dart';
import 'package:talkbie/services/story_service.dart';
import 'package:talkbie/services/theme_service.dart';
import 'package:talkbie/services/page_note_service.dart';
import 'package:talkbie/services/translate_service.dart';
import 'package:talkbie/services/voice_text_service.dart';
import 'package:talkbie/services/wallpaper_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stacked_services/stacked_services.dart';

/// A server in memory: `server.on('/chat-api/login', (body) => {...})`; a handler may throw an [OcError].
/// Every call is recorded in [calls] (path and body).
class FakeServer implements OcTransport {
  final handlers = <String, Map<String, Object?> Function(Map<String, Object?> body)>{};
  final calls = <(String, Map<String, Object?>)>[];

  /// a slow network: nothing is answered before this is done
  Future<void>? slow;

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
  Future<Map<String, Object?>> postJson(String path, Map<String, Object?> body, {bool app = false}) async {
    if (slow case final s?) await s;
    return _answer(path, body);
  }

  @override
  Future<Map<String, Object?>> get(String path, Map<String, String> query) async => _answer(path, query);

  @override
  Future<Map<String, Object?>> postForm(String path, Map<String, String> fields, Map<String, OcUpload> files) async {
    uploads.add((path, files));
    return _answer(path, fields);
  }

  /// the files of each multipart call (path, field → file)
  final uploads = <(String, Map<String, OcUpload>)>[];
}

/// The pop-up menu without a screen: records what was offered and answers with [next] (null = closed).
class FakeMenus extends MenuService {
  final shown = <({String? title, List<OcMenuAction> actions})>[];

  /// whether each menu in [shown] was asked as a grid
  final grids = <bool>[];
  String? next;

  @override
  Future<String?> show({String? title, String? description, Widget? preview, OcMenuAlign align = OcMenuAlign.center, required List<OcMenuAction> actions, String closeLabel = 'Close', bool grid = false, Rect? from}) async {
    shown.add((title: title, actions: actions));
    grids.add(grid);
    final n = next;
    next = null;
    return n;
  }
}

/// Dialogs without a screen: each answer in [answers] in turn (a String: a name typed and saved; true / false:
/// confirmed or not); none left = cancelled. [shown] records the titles.
class FakeDialogs extends DialogService {
  final answers = <Object>[];
  final shown = <String?>[];

  static FakeDialogs of() => locator<DialogService>() as FakeDialogs;

  @override
  Future<DialogResponse<T>?> showCustomDialog<T, R>({
    dynamic variant,
    String? title,
    String? description,
    bool hasImage = false,
    String? imageUrl,
    bool showIconInMainButton = false,
    String? mainButtonTitle,
    bool showIconInSecondaryButton = false,
    String? secondaryButtonTitle,
    bool showIconInAdditionalButton = false,
    String? additionalButtonTitle,
    bool takesInput = false,
    Color barrierColor = const Color(0x80000000),
    bool barrierDismissible = false,
    String barrierLabel = '',
    bool useSafeArea = true,
    dynamic customData,
    R? data,
    GlobalKey<NavigatorState>? navigatorKey,
    RouteSettings? routeSettings,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)? transitionBuilder,
  }) async {
    shown.add(title);
    if (answers.isEmpty) return DialogResponse<T>(confirmed: false);
    final a = answers.removeAt(0);
    return a is bool ? DialogResponse<T>(confirmed: a) : DialogResponse<T>(confirmed: true, data: a as T);
  }
}

/// Permissions without a phone: [states] per kind (default granted); [asked] records the requests.
class FakePermissions extends PermissionService {
  final states = <OcPermission, OcPermissionState>{};
  final asked = <OcPermission>[];
  var settingsOpened = 0;

  @override
  Future<OcPermissionState> status(OcPermission p) async => states[p] ?? OcPermissionState.granted;

  @override
  Future<OcPermissionState> request(OcPermission p) async {
    asked.add(p);
    return states[p] ?? OcPermissionState.granted;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

/// The camera, recorder, player and gallery without a phone.
class FakeMedia extends MediaService {
  OcPickedPhoto? nextPhoto;
  List<OcPickedPhoto> nextPhotos = const [];
  OcRecording? nextRecording;
  bool _rec = false;
  final played = <String>[];

  @override
  Future<void> applySpeed() async {}
  final saved = <String>[];
  String? _now;

  @override
  Future<OcPickedPhoto?> pickPhoto({required bool camera}) async => nextPhoto;

  @override
  Future<List<OcPickedPhoto>> pickPhotos({int limit = 10}) async => nextPhotos;

  @override
  bool get recording => _rec;

  @override
  Future<void> startRecording() async {
    _rec = true;
    notifyListeners();
  }

  @override
  Future<OcRecording?> stopRecording() async {
    _rec = false;
    notifyListeners();
    return nextRecording;
  }

  @override
  Future<void> cancelRecording() async {
    _rec = false;
    notifyListeners();
  }

  @override
  double get recordedSeconds => 0;

  @override
  List<double> get levels => const [.2, .6, .4];

  @override
  String? get playing => _now;

  @override
  Future<void> toggle(String url) async {
    played.add(url);
    _now = _now == url ? null : url;
    notifyListeners();
  }

  @override
  Future<void> savePhoto(String url) async => saved.add(url);
}

/// Data settings without a phone: no network watch; [bytes] is the cache size.
class FakeData extends DataService {
  int bytes = 5 * 1024 * 1024;
  var cleared = 0;

  @override
  void watch() {}

  @override
  Future<int> cacheSize() async => bytes;

  @override
  Future<void> clearCache() async {
    cleared++;
    bytes = 0;
  }
}

/// KLIPY, without KLIPY: [found] is what every question gets ([error] instead, when set); [asked] what was asked.
class FakeGifs extends GifService {
  List<OcGif> found = const [
    OcGif(url: 'https://static.klipy.com/ii/a/goal.webp', w: 498, h: 280, title: 'Goal'),
    OcGif(url: 'https://static.klipy.com/ii/a/dance.webp', w: 300, h: 300, title: 'Happy dance'),
    OcGif(url: 'https://static1.klipy.com/ii/a/no.webp', w: 220, h: 380),
  ];
  bool more = false;
  OcError? error;
  final asked = <String>[];

  Future<OcGifPage> _say(String q) async {
    asked.add(q);
    if (error case final e?) throw e;
    return (gifs: found, more: more);
  }

  @override
  Future<OcGifPage> trending({int page = 1}) => _say('trending $page');
  @override
  Future<OcGifPage> search(String q, {int page = 1}) => _say('"$q" $page');
}

/// Where the phone is, without a phone: [next] (null: not found), [name] is the street there; [opened] what the maps were asked.
class FakePlaces extends PlaceService {
  OcPlace? next = const OcPlace(lat: -1.95012, lng: 30.06124, acc: 12);
  OcPlaceProblem problem = OcPlaceProblem.notFound;
  String? name = 'KG 11 Ave, Kigali';
  final opened = <OcPlace>[];

  /// what a search finds
  List<OcFoundPlace> found = const [];
  final searched = <String>[];
  bool may = true;
  bool hasMaps = true;

  @override
  Future<bool> allowed() async => may;

  @override
  Future<({OcPlace? place, OcPlaceProblem? problem})> here() async => (place: next, problem: next == null ? problem : null);

  @override
  Future<String?> street(OcPlace p, String locale) async => name;

  @override
  Future<List<OcFoundPlace>> find(String words, String locale, {OcPlace? near}) async {
    searched.add(words);
    return found;
  }

  @override
  Future<bool> open(OcPlace p) async {
    opened.add(p);
    return hasMaps;
  }
}

/// Face ID without a phone: [next] is its answer; [asked] counts the questions.
class FakePhoneLock extends PhoneLockService {
  OcUnlock next = OcUnlock.yes;
  int asked = 0;

  /// the chats' picture is hidden in the list of recent apps
  bool hidden = false;

  @override
  Future<void> hideInRecents(bool on) async => hidden = on;

  /// screenshots are forbidden now (a view-once photo is open)
  bool secured = false;

  @override
  Future<void> secureScreen(bool on) async => secured = on;

  /// runs while the phone is asking (e.g. the app goes to the background and back)
  void Function()? during;

  @override
  Future<OcUnlock> ask({required String title, required String reason, required String cancel}) async {
    asked++;
    during?.call();
    return next;
  }
}

/// Navigation that only records where the app went.
class FakeNavigation extends NavigationService {
  final log = <String>[];
  final args = <Object?>[];

  /// what a screen gives back when it closes, by route (e.g. the photo editor's result)
  final results = <String, Object?>{};

  /// what the J6 permission page gives back (Allow → true)
  bool? permissionAnswer = true;

  void _go(String how, String route, Object? arguments) {
    log.add('$how $route');
    args.add(arguments);
  }

  String? get last => log.isEmpty ? null : log.last;

  @override
  Future<T?>? navigateTo<T>(String routeName, {dynamic arguments, int? id, bool preventDuplicates = true, Map<String, String>? parameters, RouteTransitionsBuilder? transition}) {
    _go('push', routeName, arguments);
    final r = results.remove(routeName);
    return Future.value(r as T?);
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
  Future<T?>? pushNamedAndRemoveUntil<T>(String routeName, {RoutePredicate? predicate, dynamic arguments, int? id}) {
    _go('over', routeName, arguments);
    return Future.value();
  }

  @override
  void popUntil(RoutePredicate predicate, {int? id}) {
    log.add('popUntil');
    args.add(null);
  }

  @override
  bool back<T>({dynamic result, int? id}) {
    log.add('back $result');
    args.add(result);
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
/// [server]: another one than the usual. [db]: the phone's database to use (a restart keeps it); default a new one in memory.
Future<({FakeServer server, FakeNavigation nav, FakeLive live})> setUpServices({Map<String, String> secrets = const {}, bool config = true, OcDatabase? db, FakeServer? server}) async {
  OcFeatures.matchRooms = true;   // (off in the app for now; their tests go on)
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;   // (a new database in memory per test)
  DeepLinkService.source = () => const Stream<Uri>.empty();   // (tests open links with DeepLinkService.handle)
  DeviceService.platform = ApiDevicePlatform.android;
  DeviceService.tablet = () => false;
  StartService.appVersion = () async => '1.0.0';
  // (made when something is kept in them, and gone with the test: they filled the disk once)
  final made = <String, Directory>{};
  Directory folder(String name) => made[name] ??= Directory.systemTemp.createTempSync(name);
  addTearDown(() {
    for (final d in made.values) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });
  WallpaperService.folder = () async => folder('oc-walls');
  E2eeService.mediaDir = () async => folder('oc-e2ee');
  ExpiryService.openDir = () async => folder('oc-open');
  PictureService.folder = () async => folder('oc-faces');
  await locator.reset();
  SharedPreferences.setMockInitialValues({});
  // a phone that is signed in has its key on the server already (a sign-in from before keys would send it at start: one
  // more call, which some tests count)
  final keyed = secrets.containsKey(OcStorageKeys.token) && !secrets.containsKey(OcStorageKeys.deviceKey);
  FlutterSecureStorage.setMockInitialValues({
    ...secrets,
    if (keyed) OcStorageKeys.deviceKey: 'a' * 63 + '1',
    if (keyed) OcStorageKeys.deviceKeyOnServer: '1',
  });
  server ??= FakeServer();
  final nav = FakeNavigation();
  if (config) server.on('/chat-api/config', (_) => fixture('config_en.json'));
  // end-to-end encryption: by default nobody has keys (messages go plain, as to an older app); E2EE tests override
  server.on('/chat-api/keys-get', (b) => {'bundles': <Object?>[], 'missing': [?b['uid'], ...?(b['uids'] as List?)]});
  server.on('/chat-api/keys-count', (_) => {'identity': true, 'preKeys': 100, 'signedPreKeyId': 1, 'max': 200, 'n': 1, 'waiting': false, 'others': 0});
  server.on('/chat-api/keys-devices', (_) => {'devices': <Object?>[]});
  server.on('/chat-api/keys-upload', (_) => {'identity': true, 'preKeys': 100, 'signedPreKeyId': 1, 'max': 200, 'n': 1, 'waiting': false, 'others': 0});
  server.on('/chat-api/keys-devices', (_) => {'devices': <Object?>[]});
  server.on('/chat-api/inbox', (_) => {'items': <Object?>[], 'more': false});
  server.on('/chat-api/backup-info', (_) => {'backup': null});
  final storage = StorageService();
  await storage.init();
  locator
    ..registerSingleton<StorageService>(storage)
    ..registerSingleton<LoggerService>(LoggerService())
    ..registerSingleton<NavigationService>(nav)
    ..registerLazySingleton<DialogService>(() => FakeDialogs())
    ..registerSingleton<ApiService>(ApiService(transport: server))
    ..registerSingleton<OcDatabase>(db ?? OcDatabase(NativeDatabase.memory()))
    ..registerLazySingleton<TransferService>(TransferService.new)
    ..registerLazySingleton(() => SyncService())
    ..registerLazySingleton(() => DeviceService())
    ..registerLazySingleton(() => DeviceKeyService())
    ..registerLazySingleton(() => SecurityService())
    ..registerLazySingleton(() => DevicesService())
    ..registerLazySingleton(() => RoomMarksService())
    ..registerLazySingleton(() => SavedService())
    ..registerLazySingleton(() => WallpaperService())
    ..registerLazySingleton(() => PictureService())
    ..registerLazySingleton(() => ExpiryService(), dispose: (s) => s.dispose())
    ..registerLazySingleton(() => MessageFilesService())
    ..registerLazySingleton(() => E2eeService())
    ..registerLazySingleton(() => DeepLinkService())
    ..registerLazySingleton(() => SessionService())
    ..registerLazySingleton(() => ConfigService())
    ..registerLazySingleton(() => ThemeService())
    ..registerLazySingleton(() => PageNoteService())
    ..registerLazySingleton(() => StartService())
    ..registerLazySingleton(() => ChatService())
    ..registerLazySingleton(() => RoomService())
    ..registerLazySingleton(() => MatchService())
    ..registerLazySingleton(() => BreakService())
    ..registerLazySingleton(() => BackupService())
    ..registerLazySingleton(() => StoryService())
    ..registerLazySingleton(() => CallService())
    ..registerLazySingleton(() => GroupCallService())
    ..registerLazySingleton(() => PushService())
    ..registerLazySingleton(() => NoticeService())
    ..registerLazySingleton(() => ShareService())
    ..registerLazySingleton<PlaceService>(() => FakePlaces())
    ..registerLazySingleton<GifService>(() => FakeGifs())
    ..registerLazySingleton(() => EmojiService())
    ..registerLazySingleton(() => VoiceTextService())
    ..registerLazySingleton(() => TranslateService())
    ..registerLazySingleton<PhoneLockService>(() => FakePhoneLock())
    ..registerLazySingleton(() => AppLockService())
    ..registerLazySingleton<MenuService>(() => FakeMenus())
    ..registerLazySingleton<PermissionService>(() => FakePermissions())
    ..registerLazySingleton<MediaService>(() => FakeMedia())
    ..registerLazySingleton<DataService>(() => FakeData())
    ..registerLazySingleton(() => SpaceService())
    ..registerLazySingleton(() => PermissionFlow(showPage: (kind, denied) async => (locator<NavigationService>() as FakeNavigation).permissionAnswer));
  final live = FakeLive();
  locator.registerSingleton<LiveService>(live);
  await locator<WallpaperService>().init();
  return (server: server, nav: nav, live: live);
}

/// a signed-in answer of login / signup / reset
Map<String, Object?> session(String name) => {'ok': true, 'name': name, 'token': 'tok-$name', 'exp': DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch ~/ 1000};

/// Wait until the chat has kept what came and read it back: the screens show what the phone's database holds, so a
/// message from the stream shows a moment after it arrives (ChatService.idle).
Future<void> settled() => locator<ChatService>().idle();

/// The account's backup on the server, shared by the phones of a test: [serve] on each phone's server, after its
/// services are set up.
class FakeBackup {
  Uint8List? file;
  Map<String, Object?> fields = const {};
  int at = DateTime(2026, 12, 20, 9, 30).millisecondsSinceEpoch;
  int puts = 0, downloads = 0;

  void serve(FakeServer server) {
    server.on('/chat-api/backup-put', (b) {
      file = Uint8List.fromList(server.uploads.last.$2['file']!.bytes);
      fields = Map.of(b);
      puts++;
      return {'at': at, 'size': file!.length, 'sha256': b['sha256']};
    });
    server.on('/chat-api/backup-info', (_) => {
          'backup': file == null
              ? null
              : {
                  'url': '/api/backups/file/b.bin',
                  'size': file!.length,
                  'at': at,
                  'version': int.parse(fields['version'] as String),
                  'meta': jsonDecode(fields['meta'] as String),
                  'keyCheck': fields['keyCheck'],
                  'sha256': fields['sha256'],
                },
        });
    server.on('/chat-api/backup-delete', (_) {
      file = null;
      return <String, Object?>{};
    });
    locator<ApiService>().downloadMine = (url, {int size = 0}) async {
      downloads++;
      return file!;
    };
  }
}
