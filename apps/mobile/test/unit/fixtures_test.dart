import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';

/// The answers captured from a real server (test accounts only, test/fixtures/) must read into the generated models,
/// and writing them back must give the same JSON: the models and the API description agree.
Map<String, Object?> fixture(String name) => jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, Object?>;

void roundTrip<T>(String name, T Function(Map<String, Object?>) read, Map<String, Object?> Function(T) write) {
  test(name, () {
    final json = fixture(name);
    final model = read(json);
    expect(jsonDecode(jsonEncode(write(model))), json);
  });
}

void main() {
  group('answers', () {
    roundTrip('config_en.json', ApiConfig.fromJson, (m) => m.toJson());
    roundTrip('history_pm.json', ApiHistoryResult.fromJson, (m) => m.toJson());
    roundTrip('groups.json', ApiGroupsResult.fromJson, (m) => m.toJson());
    roundTrip('people.json', ApiPeopleResult.fromJson, (m) => m.toJson());
    roundTrip('match_list.json', ApiMatchList.fromJson, (m) => m.toJson());
  });

  group('stream', () {
    for (final who in ['member', 'team', 'guest']) {
      test('hello ($who)', () {
        final e = ApiStreamEvent.fromJson(fixture('hello_$who.json'));
        expect(e, isA<ApiHelloEvent>());
        expect((e as ApiHelloEvent).staff, who == 'team');
        expect(jsonDecode(jsonEncode(e.toJson())), fixture('hello_$who.json'));
      });
    }

    test('events.jsonl: every line is a known event', () {
      final lines = File('test/fixtures/events.jsonl').readAsLinesSync().where((l) => l.trim().isNotEmpty);
      expect(lines, isNotEmpty);
      for (final l in lines) {
        final e = ApiStreamEvent.fromJson(jsonDecode(l) as Map<String, Object?>);
        expect(e, isNot(isA<ApiUnknownStreamEvent>()), reason: l.substring(0, 40));
      }
    });

    test('an event the app does not know yet is kept as unknown, not an error', () {
      expect(ApiStreamEvent.fromJson({'type': 'fromTheFuture', 'x': 1}), isA<ApiUnknownStreamEvent>());
    });
  });
}
