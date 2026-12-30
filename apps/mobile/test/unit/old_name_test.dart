// The app is TalkBie: its old name (it was made as "OddsClub") is nowhere in it, except where a phone that has an older
// version is brought along: its chat file and its colour theme.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/storage_service.dart';
import 'package:talkbie/services/theme_service.dart';

import '../helpers/oc_test_services.dart';

const _allowed = {
  'lib/services/db/oc_database.dart': 1,
  'lib/services/theme_service.dart': 1,
};

void main() {
  test('the old name is nowhere in the app', () {
    final found = <String, int>{};
    for (final top in ['lib', 'test', 'integration_test', 'tool', 'store', 'assets', 'android/app/src', 'ios/Runner', 'ios/TalkBieShare', 'ios/TalkBieScreen', 'ios/Runner.xcodeproj/project.pbxproj', 'pubspec.yaml', 'README.md']) {
      final files = FileSystemEntity.isDirectorySync(top) ? Directory(top).listSync(recursive: true).whereType<File>() : [if (File(top).existsSync()) File(top)];
      for (final f in files) {
        if (f.path.endsWith('old_name_test.dart')) continue;
        final n = 'oddsclub'.allMatches(String.fromCharCodes(f.readAsBytesSync()).toLowerCase()).length;
        if (n > 0 || f.path.toLowerCase().contains('oddsclub')) found[f.path] = n;
      }
    }
    expect(found, _allowed);
  });

  group('the chat file of an older version', () {
    late Directory dir;
    File at(String name) => File('${dir.path}/$name');
    List<String> names() => [for (final f in dir.listSync()) f.uri.pathSegments.last]..sort();
    setUp(() => dir = Directory.systemTemp.createTempSync('oc-name'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('is moved with its parts, once', () {
      at('oddsclub-chat.sqlite').writeAsStringSync('chats');
      at('oddsclub-chat.sqlite-wal').writeAsStringSync('last messages');
      expect(ocChatFile(dir).readAsStringSync(), 'chats');
      expect(names(), ['talkbie-chat.sqlite', 'talkbie-chat.sqlite-wal']);
      expect(ocChatFile(dir).path, at('talkbie-chat.sqlite').path);
    });

    test('a move that was cut short goes on', () {
      at('oddsclub-chat.sqlite').writeAsStringSync('chats');
      at('talkbie-chat.sqlite-wal').writeAsStringSync('last messages');
      expect(ocChatFile(dir).readAsStringSync(), 'chats');
      expect(at('talkbie-chat.sqlite-wal').readAsStringSync(), 'last messages');
    });

    test('can’t be moved: used where it is, with all its parts', () {
      at('oddsclub-chat.sqlite').writeAsStringSync('chats');
      at('oddsclub-chat.sqlite-shm').writeAsStringSync('x');
      at('oddsclub-chat.sqlite-wal').writeAsStringSync('last messages');
      Directory('${dir.path}/talkbie-chat.sqlite-shm').createSync();   // (in the way)
      expect(ocChatFile(dir).path, at('oddsclub-chat.sqlite').path);
      expect(at('oddsclub-chat.sqlite-wal').readAsStringSync(), 'last messages');
    });

    test('a new phone: the new name', () => expect(ocChatFile(dir).path, at('talkbie-chat.sqlite').path));
  });

  test('the colour theme picked in an older version stays picked', () async {
    await setUpServices();
    await locator<StorageService>().write(OcStorageKeys.palette, 'oddsclub');
    final t = ThemeService();
    expect(t.palette.id, 'claret');
  });
}
