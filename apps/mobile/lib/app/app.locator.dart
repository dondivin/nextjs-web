// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// StackedLocatorGenerator
// **************************************************************************

// ignore_for_file: public_member_api_docs, implementation_imports, depend_on_referenced_packages

import 'package:stacked_services/src/dialog/dialog_service.dart';
import 'package:stacked_services/src/navigation/navigation_service.dart';
import 'package:stacked_shared/stacked_shared.dart';

import '../services/api_service.dart';
import '../services/app_lock_service.dart';
import '../services/backup_service.dart';
import '../services/break_service.dart';
import '../services/call_service.dart';
import '../services/chat_service.dart';
import '../services/config_service.dart';
import '../services/data_service.dart';
import '../services/db/oc_database.dart';
import '../services/deep_link_service.dart';
import '../services/device_key_service.dart';
import '../services/device_service.dart';
import '../services/devices_service.dart';
import '../services/e2ee_service.dart';
import '../services/emoji_service.dart';
import '../services/expiry_service.dart';
import '../services/gif_service.dart';
import '../services/group_call_service.dart';
import '../services/live_service.dart';
import '../services/logger_service.dart';
import '../services/match_service.dart';
import '../services/media_service.dart';
import '../services/menu_service.dart';
import '../services/message_files_service.dart';
import '../services/notice_service.dart';
import '../services/page_note_service.dart';
import '../services/permission_service.dart';
import '../services/phone_lock.dart';
import '../services/picture_service.dart';
import '../services/place_service.dart';
import '../services/push_service.dart';
import '../services/room_marks_service.dart';
import '../services/room_service.dart';
import '../services/saved_service.dart';
import '../services/security_service.dart';
import '../services/session_service.dart';
import '../services/share_service.dart';
import '../services/space_service.dart';
import '../services/start_service.dart';
import '../services/storage_service.dart';
import '../services/story_service.dart';
import '../services/sync_service.dart';
import '../services/theme_service.dart';
import '../services/transfer_service.dart';
import '../services/translate_service.dart';
import '../services/voice_text_service.dart';
import '../services/wallpaper_service.dart';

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
  locator.registerLazySingleton(() => RoomMarksService());
  locator.registerLazySingleton(() => SavedService());
  final wallpaperService = WallpaperService();
  await wallpaperService.init();
  locator.registerSingleton(wallpaperService);

  locator.registerLazySingleton(() => PictureService());
  locator.registerLazySingleton(() => ExpiryService());
  locator.registerLazySingleton(() => MessageFilesService());
  locator.registerLazySingleton(() => DeepLinkService());
  locator.registerLazySingleton(() => SessionService());
  locator.registerLazySingleton(() => ConfigService());
  locator.registerLazySingleton(() => ThemeService());
  locator.registerLazySingleton(() => LiveService());
  locator.registerLazySingleton(() => PageNoteService());
  locator.registerLazySingleton(() => ChatService());
  locator.registerLazySingleton(() => RoomService());
  locator.registerLazySingleton(() => StartService());
  locator.registerLazySingleton(() => MatchService());
  locator.registerLazySingleton(() => BreakService());
  locator.registerLazySingleton(() => BackupService());
  locator.registerLazySingleton(() => DevicesService());
  locator.registerLazySingleton(() => MenuService());
  locator.registerLazySingleton(() => PermissionService());
  locator.registerLazySingleton(() => PermissionFlow());
  locator.registerLazySingleton(() => MediaService());
  locator.registerLazySingleton(() => DataService());
  locator.registerLazySingleton(() => SpaceService());
  locator.registerLazySingleton(() => StoryService());
  locator.registerLazySingleton(() => CallService());
  locator.registerLazySingleton(() => GroupCallService());
  locator.registerLazySingleton(() => PushService());
  locator.registerLazySingleton(() => NoticeService());
  locator.registerLazySingleton(() => ShareService());
  locator.registerLazySingleton(() => PlaceService());
  locator.registerLazySingleton(() => GifService());
  locator.registerLazySingleton(() => EmojiService());
  locator.registerLazySingleton(() => VoiceTextService());
  locator.registerLazySingleton(() => TransferService());
  locator.registerLazySingleton(() => TranslateService());
  locator.registerLazySingleton(() => PhoneLockService());
  locator.registerLazySingleton(() => AppLockService());
}
