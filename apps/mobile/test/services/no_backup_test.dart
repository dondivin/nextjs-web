import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/services/oc_no_backup.dart';

/// The files of chats stay out of the phone's own backup (Google, iCloud).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late List<MethodCall> calls;

  setUp(() {
    root = Directory.systemTemp.createTempSync('oc-no-backup');
    calls = [];
    messenger.setMockMethodCallHandler(OcNoBackup.channel, (c) async {
      calls.add(c);
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(OcNoBackup.channel, null);
    root.deleteSync(recursive: true);
  });

  test('iPhone: the folder is made, then marked; again when it was deleted meanwhile (signed out)', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final dir = Directory('${root.path}/message-files');
    expect((await OcNoBackup.keepOut(dir)).path, dir.path);
    expect(dir.existsSync(), isTrue);
    expect([for (final c in calls) (c.method, c.arguments)], [('exclude', dir.path)]);

    dir.deleteSync();
    await OcNoBackup.keepOut(dir);
    expect(dir.existsSync(), isTrue);
    expect(calls, hasLength(2));
  });

  test('iPhone: a folder that can\'t be marked can still be used', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(OcNoBackup.channel, (_) async => throw PlatformException(code: 'no_backup'));
    expect((await OcNoBackup.keepOut(Directory('${root.path}/a'))).existsSync(), isTrue);
  });

  test('Android: nothing to ask at run time, the rules are in the app', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect((await OcNoBackup.keepOut(Directory('${root.path}/a'))).existsSync(), isTrue);
    expect(calls, isEmpty);
  });

  test('Android: the files, the database and the secrets are excluded in every kind of backup, and the manifest names the rules', () {
    const main = 'android/app/src/main';
    final manifest = File('$main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));

    String part(String xml, String tag) => RegExp('<$tag>(.*?)</$tag>', dotAll: true).firstMatch(xml)![1]!;
    final old = File('$main/res/xml/backup_rules.xml').readAsStringSync();   // Android 11 and older
    final now = File('$main/res/xml/data_extraction_rules.xml').readAsStringSync();   // Android 12 and newer
    for (final rules in [part(old, 'full-backup-content'), part(now, 'cloud-backup'), part(now, 'device-transfer')]) {
      for (final folder in OcNoBackup.folders) {
        expect(rules, contains('<exclude domain="file" path="$folder" />'));
      }
      for (final end in ['', '-wal', '-shm', '-journal', '.enc']) {
        expect(rules, contains('<exclude domain="file" path="${OcNoBackup.database}$end" />'));
      }
      for (final file in OcNoBackup.secrets) {
        expect(rules, contains('<exclude domain="sharedpref" path="$file" />'));
      }
      expect(rules, isNot(contains('<include')));   // (one include would leave out everything that isn't named)
    }
  });

  test('the two services keep their files in those folders, and go through here', () {
    final sources = [for (final f in ['expiry_service', 'e2ee_service']) File('lib/services/$f.dart').readAsStringSync()].join();
    expect('OcNoBackup.keepOut('.allMatches(sources), hasLength(OcNoBackup.folders.length));
    expect(sources, contains('OcNoBackup.messageFiles'));
    expect(sources, contains('OcNoBackup.sealedFiles'));
  });
}
