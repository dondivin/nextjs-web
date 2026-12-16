import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/constants/oc_env.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/ui/widgets/common/oc_page.dart';
import 'package:oddsclub/ui/widgets/common/oc_toast.dart';

/// Shared steps of the end-to-end tests (dev API with `pnpm seed:test` only).
String t(String key, [Map<String, Object> vars = const {}]) => locator<ConfigService>().t(key, vars);

Future<void> until(WidgetTester tester, Finder f, {Duration max = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(max);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 150));
    if (f.evaluate().isNotEmpty) return;
  }
  fail('not found in time: $f');
}

/// wait until [f] has left the screen (a screen closed, its animation done)
Future<void> gone(WidgetTester tester, Finder f, {Duration max = const Duration(seconds: 10)}) async {
  final end = DateTime.now().add(max);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 150));
    if (f.evaluate().isEmpty) return;
  }
  fail('still on screen: $f');
}

/// a marker the screenshot watcher reacts to, then time for it
Future<void> shot(WidgetTester tester, String name) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // ignore: avoid_print
  print('SHOT $name');
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  // long screens build their lower parts only when scrolled to
  if (find.text(text).evaluate().isEmpty && find.byType(Scrollable).evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(find.text(text), 250, scrollable: mainScroll(), maxScrolls: 40);
  }
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f, warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> type(WidgetTester tester, int index, String text) async {
  await tester.enterText(find.byType(TextField).at(index), text);
  await tester.pump();
}

/// let the start finish: the kept list first, then the server's answer (which may end an old sign-in)
Future<void> settle(WidgetTester tester, [Duration d = const Duration(seconds: 4)]) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// a long-press held in real time (the integration binding runs real timers: `tester.longPress` can be too short)
/// Presses near the top-left of [f], away from anything right under it (a message's reaction chips).
Future<void> hold(WidgetTester tester, Finder f) async {
  final g = await tester.startGesture(tester.getTopLeft(f) + const Offset(8, 6));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 300));
}

/// the list of the screen on top (not a text field's own scroller)
Finder mainScroll() {
  final page = find.byType(OcPage);
  if (page.evaluate().isNotEmpty) return find.descendant(of: page.last, matching: find.byType(Scrollable)).first;
  return find.byType(Scrollable).first;
}

/// let a toast go (it may cover the header)
Future<void> noToast(WidgetTester tester) async {
  for (var i = 0; i < 30 && find.byType(OcToast).evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// The newest sign-in code sent to [email], read from the dev server's test mailbox (`MAIL_TEST=on`, see
/// GET /docs/test-mail). Waits for it to arrive.
Future<String> codeSentTo(String email, {DateTime? after}) async {
  final since = (after ?? DateTime.now().subtract(const Duration(minutes: 1))).millisecondsSinceEpoch;
  for (var i = 0; i < 40; i++) {
    final res = await http.get(Uri.parse('${OcEnv.apiBase}/docs/test-mail?to=${Uri.encodeQueryComponent(email)}'));
    if (res.statusCode == 404) throw StateError('the dev API keeps no test emails: start it with MAIL_TEST=on');
    final mails = (jsonDecode(res.body) as Map)['mails'] as List;
    for (final m in mails.cast<Map>()) {
      final code = RegExp(r'\b(\d{6})\b').firstMatch('${m['subject']}')?.group(1);
      if (code != null && (m['at'] as num) >= since) return code;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  throw StateError('no sign-in code reached $email');
}

/// Signs in through the app's screens from Welcome: email, then the code from the test mailbox.
Future<void> signInInApp(WidgetTester tester, String email) async {
  await tapText(tester, t('app.getStarted'));
  await until(tester, find.text(t('app.signInTitle')));
  final asked = DateTime.now();
  await type(tester, 0, email);
  await tapText(tester, t('auth.sendCode'));
  await until(tester, find.text(t('auth.codeTitle')));
  await type(tester, 0, await codeSentTo(email, after: asked));   // (6 digits: sent by itself)
}

/// Another test member, acting through the API (not the app).
class OtherMember {
  OtherMember._(this.token);
  final String token;

  static Future<OtherMember> signIn(String email) async {
    final r = await _post('/chat-api/login', {'email': email, 'password': 'oddsclub-test-1'}, null);
    return OtherMember._(r['token'] as String);
  }

  /// a new throwaway account (for tests that delete one)
  static Future<OtherMember> signUp(String email, String name) async {
    final r = await _post('/chat-api/signup', {'email': email, 'password': 'oddsclub-test-1', 'name': name}, null);
    return OtherMember._(r['token'] as String);
  }

  Future<Map<String, Object?>> call(String action, Map<String, Object?> body) => _post('/chat-api/$action', body, token);

  /// a member's id, found by name
  Future<String> idOf(String name) async {
    final r = await call('people', {'q': name});
    return ((r['people'] as List).first as Map)['uid'] as String;
  }

  static Future<Map<String, Object?>> _post(String path, Map<String, Object?> body, String? token) async {
    final res = await http.post(Uri.parse(OcEnv.apiBase + path),
        headers: {'content-type': 'application/json', 'x-oc-client': 'app', if (token != null) 'authorization': 'JWT $token'}, body: jsonEncode(body));
    final j = jsonDecode(res.body) as Map<String, Object?>;
    if (res.statusCode != 200) throw StateError('$path: ${res.statusCode} ${j['error']}');
    return j;
  }
}
