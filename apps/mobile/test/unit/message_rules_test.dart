import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/utils/message_rules.dart';

String? key(String text, {bool team = false, bool shared = true, int slow = 0, String? last, DateTime? lastAt, List<String> banned = const []}) =>
    OcMessageRules.check(text, maxLength: 20, team: team, shared: shared, slowLeft: slow, lastText: last, lastAt: lastAt, bannedWords: banned)?.$1;

void main() {
  test('every rule, in the server order', () {
    expect(key('hello there'), isNull);
    expect(key('x' * 21), 'chat.err.tooLong');
    expect(key('⚽🔥' * 10), isNull, reason: 'emoji count as one letter each');
    expect(key('hi', slow: 3), 'rule.slow');
    expect(key('hi', slow: 3, shared: false), isNull, reason: 'no slow mode in one-to-one chats');
    expect(key('see bet365.com'), 'rule.noLinks');
    expect(key('www.x'), 'rule.noLinks');
    expect(key('a@b.co'), 'rule.emails');
    expect(key('+254 712 345 678'), 'rule.phones');
    expect(key('call 2-1 at 20:45'), isNull);
    expect(key('dm me'), 'rule.scams');
    expect(key('you 1d10t', banned: ['idiot']), 'rule.language');
    expect(key('GOALLLLLL SAKA!!'), 'rule.caps');
    expect(key('ggggggggggg'), 'rule.spam');
    final now = DateTime.now();
    expect(key('same', last: 'Same', lastAt: now), 'rule.repeat');
    expect(key('same', last: 'Same', lastAt: now.subtract(const Duration(minutes: 3))), isNull);
  });

  test('the team skips everything but the length', () {
    expect(key('dm me at a@b.co', team: true), isNull);
    expect(key('x' * 21, team: true), 'chat.err.tooLong');
  });
}
