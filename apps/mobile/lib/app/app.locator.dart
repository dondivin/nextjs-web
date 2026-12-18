// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// StackedLocatorGenerator
// **************************************************************************

// ignore_for_file: public_member_api_docs, implementation_imports, depend_on_referenced_packages

import 'package:stacked_services/src/dialog/dialog_service.dart';
import 'package:stacked_services/src/navigation/navigation_service.dart';
import 'package:stacked_services/src/snackbar/snackbar_service.dart';
import 'package:stacked_shared/stacked_shared.dart';

import '../services/api_service.dart';
import '../services/break_service.dart';
import '../services/call_service.dart';
import '../services/chat_service.dart';
import '../services/config_service.dart';
import '../services/data_service.dart';
import '../services/db/oc_database.dart';
import '../services/deep_link_service.dart';
import '../services/device_key_service.dart';
import '../services/device_service.dart';
import '../services/e2ee_service.dart';
import '../services/live_service.dart';
import '../services/logger_service.dart';
import '../services/match_service.dart';
import '../services/media_service.dart';
import '../services/menu_service.dart';
import '../services/permission_service.dart';
import '../services/push_service.dart';
import '../services/room_service.dart';
import '../services/security_service.dart';
import '../services/session_service.dart';
import '../services/start_service.dart';
import '../services/storage_service.dart';
import '../services/story_service.dart';
import '../services/sync_service.dart';
import '../services/theme_service.dart';
import '../services/toast_service.dart';

final locator = StackedLocator.instance;

Future<void> setupLocator({
  String? environment,
  EnvironmentFilter? environmentFilter,
}) async {
  // Register environments
  locator.registerEnvironment(
    environment: environment,
    environmentFilter: environmentFilter,
  );

  // Register dependencies
  locator.registerLazySingleton(() => NavigationService());
  locator.registerLazySingleton(() => DialogService());
  locator.registerLazySingleton(() => SnackbarService());
  final storageService = StorageService();
  await storageService.init();
  locator.registerSingleton(storageService);

  locator.registerLazySingleton(() => LoggerService());
  locator.registerLazySingleton(() => ApiService());
  locator.registerLazySingleton(() => OcDatabase());
  locator.registerLazySingleton(() => SyncService());
  locator.registerLazySingleton(() => DeviceService());
  locator.registerLazySingleton(() => DeviceKeyService());
  locator.registerLazySingleton(() => SecurityService());
  locator.registerLazySingleton(() => E2eeService());
  locator.registerLazySingleton(() => DeepLinkService());
  locator.registerLazySingleton(() => SessionService());
  locator.registerLazySingleton(() => ConfigService());
  locator.registerLazySingleton(() => ThemeService());
  locator.registerLazySingleton(() => LiveService());
  locator.registerLazySingleton(() => ToastService());
  locator.registerLazySingleton(() => ChatService());
  locator.registerLazySingleton(() => RoomService());
  locator.registerLazySingleton(() => StartService());
  locator.registerLazySingleton(() => MatchService());
  locator.registerLazySingleton(() => BreakService());
  locator.registerLazySingleton(() => MenuService());
  locator.registerLazySingleton(() => PermissionService());
  locator.registerLazySingleton(() => PermissionFlow());
  locator.registerLazySingleton(() => MediaService());
  locator.registerLazySingleton(() => DataService());
  locator.registerLazySingleton(() => StoryService());
  locator.registerLazySingleton(() => CallService());
  locator.registerLazySingleton(() => PushService());
}
