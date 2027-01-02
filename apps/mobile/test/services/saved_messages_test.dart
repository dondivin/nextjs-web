import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/constants/oc_storage_keys.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/services/chat_service.dart';
import 'package:talkbie/services/config_service.dart';
import 'package:talkbie/services/db/oc_database.dart';
import 'package:talkbie/services/db/oc_repositories.dart';
import 'package:talkbie/services/saved_service.dart';
import 'package:talkbie/services/session_service.dart';
import 'package:talkbie/services/storage_service.dart';

import '../helpers/oc_test_services.dart';

/// Saved messages are in the phone's encrypted database, never in the preferences (plain text, in the phone's own backup).
void main() {
  final hello = fixture('hello_member.json'), ana = hello['uid']! as String;
  Map<String, Object?> saved(String id, String text, int at) => {
        'room': 'lounge', 'roomTitle': 'Lounge', 'author': 'Ben', 'savedAt': at,
        'message': {'id': id, 'by': 'ben', 'text': text, 'ts': at, 'room': 'lounge', 'reactions': <String, Object?>{}},
      };
  OcSaved one(String id, String text, int at) => OcSaved.fromJson(saved(id, text, at));
  List<String> texts() => [for (final x in locator<ChatService>().saved) x.message.text];
  String? plain() => locator<StorageService>().read(OcStorageKeys.saved);

  /// the app on a phone with this database; [old]: what an older version left in the preferences
  Future<FakeLive> phone(OcDatabase db, {String? old, String? uid}) async {
    final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana'}, db: db);
    if (old != null) await locator<StorageService>().write(OcStorageKeys.saved, old);
    await locator<ConfigService>().load();
    await locator<SessionService>().restore();
    locator<ChatService>().attach();
    s.live.emit({...hello, 'uid': uid ?? ana});
    await settled();
    return s.live;
  }

  late OcDatabase db;
  setUp(() => db = OcDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('those of an older version move into the database once, the damaged ones left out, and the plain copy goes', () async {
    await phone(db, old: jsonEncode([saved('a', 'secret one', 10), {'room': 'x'}, 7, saved('b', 'secret two', 20)]));
    expect(texts(), ['secret two', 'secret one']);
    expect(plain(), isNull);
    await phone(db);
    expect(texts(), ['secret two', 'secret one']);
  });

  test('a list that is damaged as a whole doesn\'t stop the chat', () async {
    await phone(db, old: '[{"room":');
    expect(texts(), isEmpty);
    expect(plain(), isNull);
    expect(locator<ChatService>().ready, isTrue);
  });

  test('a copy the phone\'s backup brought back is added; what is here already stays as it is', () async {
    await phone(db, old: jsonEncode([saved('a', 'first', 10)]));
    await phone(db, old: jsonEncode([saved('a', 'older copy', 5), saved('c', 'third', 30)]));
    expect(texts(), ['third', 'first']);
  });

  test('the database can\'t be written: the old copy stays, and it is done the next time', () async {
    await db.customStatement('DROP TABLE saved_messages');
    await phone(db, old: jsonEncode([saved('a', 'kept', 10)]));
    expect(plain(), contains('kept'));
    await expectLater(locator<ChatService>().phoneOnly(), throwsA(anything), reason: 'no backup that says there are none');
    await db.customStatement('CREATE TABLE saved_messages (uid TEXT NOT NULL, id TEXT NOT NULL, at INTEGER NOT NULL, json TEXT NOT NULL, PRIMARY KEY (uid, id))');
    expect((await locator<ChatService>().phoneOnly())['saved'], hasLength(1));
    expect(texts(), ['kept']);
    expect(plain(), isNull);
  });

  test('signed out: not shown, and there when I come back; another account on this phone never sees them', () async {
    await phone(db);
    final chat = locator<ChatService>();
    final m = [for (final r in chat.rooms) ...chat.messages(r.id)].firstWhere(chat.canSave);
    await chat.setSaved('lounge', m, true);
    expect(chat.isSaved(m.id), isTrue);
    await chat.signedOut();
    expect(chat.saved, isEmpty);

    await phone(db, uid: '6b0000000000000000000099');
    expect(texts(), isEmpty);
    await phone(db);
    expect(locator<ChatService>().isSaved(m.id), isTrue);
    await locator<ChatService>().setSaved('lounge', m, false);
    await phone(db);
    expect(texts(), isEmpty);
  });

  test('the account is deleted: they are too, and only its own', () async {
    await SavedRepository(db).put('other', [one('z', 'theirs', 1)]);
    await phone(db, old: jsonEncode([saved('a', 'mine', 10)]));
    await locator<SavedService>().forget();
    expect(await SavedRepository(db).all(ana), isEmpty);
    expect(await SavedRepository(db).all('other'), hasLength(1));
  });

  test('a database of the version before gets the table and keeps its messages', () async {
    final old = OcDatabase(NativeDatabase.memory(setup: (raw) => raw.execute('''
        PRAGMA user_version = 5;
        CREATE TABLE messages (id TEXT NOT NULL PRIMARY KEY, room TEXT NOT NULL, ts INTEGER NOT NULL, up INTEGER NOT NULL DEFAULT 0, json TEXT NOT NULL);
        INSERT INTO messages (id, room, ts, up, json) VALUES ('m1', 'lounge', 100, 0, '{}');
      ''')));
    addTearDown(old.close);
    await SavedRepository(old).put(ana, [one('a', 'kept', 10)]);
    expect(await SavedRepository(old).all(ana), hasLength(1));
    expect(await old.select(old.messages).get(), hasLength(1));
  });

  test('nothing writes them to the preferences again', () {
    final found = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart'))
          for (final l in f.readAsLinesSync())
            if (l.contains('OcStorageKeys.saved')) l.trim(),
    ];
    expect(found, ['final raw = _storage.read(OcStorageKeys.saved);', 'await _storage.write(OcStorageKeys.saved, null);']);
  });
}
