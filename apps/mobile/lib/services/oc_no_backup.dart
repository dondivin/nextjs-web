import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The files of chats stay out of the phone's own backup (Google, iCloud, a computer): they would fill the member's space there, and those of
/// encrypted chats are kept opened. What a new phone needs comes from the server and from the app's own backup (BackupService).
///
/// - Android: by name, in the app (res/xml/backup_rules.xml up to Android 11, res/xml/data_extraction_rules.xml since 12).
/// - iPhone: each folder carries a mark (NoBackup.swift), with everything in it. The mark goes when the folder is deleted, so
///   it is put again each time the folder is asked for.
abstract final class OcNoBackup {
  static const channel = MethodChannel('talkbie/no_backup');

  /// in the app's support folder: ExpiryService.openDir, E2eeService.mediaDir. Another name goes in the two Android files too.
  static const messageFiles = 'message-files', sealedFiles = 'e2ee-media';
  static const folders = [messageFiles, sealedFiles];

  /// Android only: what a restored copy could not open, because its key stays with the old install. The database (oc_database.dart) with
  /// its parts, and the files of secure storage; also the phone's address for notifications (Google's).
  static const database = 'talkbie-chat.sqlite';
  static const secrets = ['FlutterSecureStorage.xml', 'FlutterSecureKeyStorage.xml', 'com.google.android.gms.appid.xml'];

  /// [dir], made when it isn't there, and left out of the backup
  static Future<Directory> keepOut(Directory dir) async {
    await dir.create(recursive: true);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await channel.invokeMethod<void>('exclude', dir.path);
      } catch (e) {
        debugPrint('[OcNoBackup] ${dir.path} stays in the backup: $e');   // (the chat works all the same; tried again next time)
      }
    }
    return dir;
  }
}
