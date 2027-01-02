// Who writes and who sends links in a group, links that aren't what they look like or lead somewhere dangerous, and what
// tells me about a chat request (owner, 2027-01-02). To look at the pages: SHOTS=/some/folder [FRENCH=config.json].
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/app/app.locator.dart';
import 'package:talkbie/app/app.router.dart';
import 'package:talkbie/models/chat_room.dart';
import 'package:talkbie/models/oc_error.dart';
import 'package:talkbie/services/notice_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_view.dart';
import 'package:talkbie/ui/views/conversation/conversation_viewmodel.dart';
import 'package:talkbie/ui/views/group_form/group_form_view.dart';
import 'package:talkbie/ui/views/group_form/group_form_viewmodel.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';
import 'package:talkbie/utils/links.dart';

import '../tool/render_store_test.dart' show loadFonts;
import 'invites_test.dart' show chat, chid, cleo, close, gid, live, nav, phone, place, pm, screen, server, groupsAre, shoot, show, t;

const g = 'g:$gid';
Map<String, Object?> mine({String post = 'everyone', String links = 'admins', bool admin = false, bool? contact, Map<String, Object?> more = const {}}) =>
    {...place(gid, 'member'), 'post': post, 'links': links, 'isAdmin': admin, 'isOwner': admin, 'canPost': admin || post == 'everyone', 'contact': contact ?? true, ...more};
Map<String, Object?> asks(String uid) => {'type': 'pm', 'uid': uid, 'rel': {'uid': uid, 'status': 'pending-in', 'id': '6b1e9be452f3730f6bbe9c99', 'at': 1797168134056, 'note': 'hello'}};

class _Dialogs extends DialogService {
  final asked = <String?>[];
  bool yes = false;
  @override
  Future<DialogResponse<T>?> showCustomDialog<T, R>({dynamic variant, String? title, String? description, bool? hasImage, String? imageUrl, bool? showIconInMainButton, String? mainButtonTitle, bool? showIconInSecondaryButton, String? secondaryButtonTitle, bool? showIconInAdditionalButton, String? additionalButtonTitle, bool? takesInput, Color barrierColor = Colors.black54, bool barrierDismissible = false, String barrierLabel = '', bool useSafeArea = true, RouteSettings? routeSettings, GlobalKey<NavigatorState>? navigatorKey, RouteTransitionsBuilder? transitionBuilder, dynamic customData, R? data}) async {
    asked.add(description);
    return DialogResponse<T>(confirmed: yes);
  }
}

void main() {
  test('links in a group: its admins, or everyone when it lets them; never by a server that has no such choice', () async {
    await phone(groups: [mine()]);
    const link = 'see bbc.com/news';
    expect(chat.problem(g, link), t('rule.linksAdmins'));
    expect(chat.problem(g, 'hello'), isNull);
    for (final (group, why) in [
      (mine(links: 'everyone'), null), (mine(admin: true), null), (mine(more: {'links': null}), 'rule.linksAdmins'), (mine(admin: true, more: {'links': null}), 'rule.linksAdmins'),
    ]) {
      live.emit({'type': 'noop'});
      await groupsAre([group]);
      expect(chat.problem(g, link), why == null ? null : t(why), reason: '${group['links']} ${group['isAdmin']}');
    }
  });

  test('only its admins write: the others read it in the gate, may react and vote, and go into a call that is on', () async {
    await phone(groups: [mine(post: 'admins')]);
    final m = ConversationViewModel(roomId: g);
    await m.open();
    expect(m.gate, OcGate.adminsOnly);
    expect(m.gateView.text, t('groups.gate.adminsOnly'));
    expect([m.canReact, m.canCallGroup], [true, false]);
    await groupsAre([mine(post: 'admins', admin: true)]);
    expect([m.gate, m.canCallGroup], [null, true]);
    m.dispose();
  });

  test('a dangerous site is refused as soon as it is known, and not sent in any chat', () async {
    await phone();
    server.on('/chat-api/link-preview', (_) => {'preview': null, 'unsafe': true});
    final m = ConversationViewModel(roomId: pm);
    await m.open();
    m.text.text = 'https://bad.example.com/login';
    for (var i = 0; i < 80 && m.note == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(m.note, t('rule.unsafeLink'));
    m.unsay();
    await m.send();
    expect([m.note, m.text.text], [t('rule.unsafeLink'), 'https://bad.example.com/login'], reason: 'what I wrote stays');
    expect(server.paths, isNot(contains('/chat-api/send')));
    m.dispose();
  });

  test('sent before that was known: it stays on this phone, and says why', () async {
    await phone();
    server.on('/chat-api/link-preview', (_) => {'preview': null, 'unsafe': true});
    Object? error;
    try {
      await chat.send(pm, 'see https://bad.example.com', link: 'https://bad.example.com');
    } on OcError catch (e) {
      error = e.message;
    }
    for (var i = 0; i < 80 && chat.stateOf(chat.messages(pm).last) != OcSendState.failed; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(chat.stateOf(chat.messages(pm).last), OcSendState.failed);
    expect(error, anyOf(isNull, t('rule.unsafeLink')));
    expect(server.paths, isNot(contains('/chat-api/send')));
  });

  test('a link that isn’t what it looks like', () {
    for (final (url, odd, host) in [
      ('https://bbc.com/news', null, 'bbc.com'), ('www.bbc.com', null, 'www.bbc.com'), ('https://café-de-paris.fr', null, 'xn--caf-de-paris-deb.fr'), ('https://яндекс.рф', null, 'xn--d1acpjx3f.xn--p1ai'),
      ('https://mybank.com@other.site/x', OcOddLink.hidden, 'other.site'),
      ('https://аpple.com', OcOddLink.letters, 'xn--pple-43d.com'), ('https://xn--pple-43d.com', OcOddLink.letters, 'xn--pple-43d.com'),
      ('http://196.44.1.9/login', OcOddLink.number, '196.44.1.9'), ('http://3232235777/', OcOddLink.number, null),
      ('https://files.example.com/TalkBie.APK?x=1', OcOddLink.file, 'files.example.com'), ('https://files.example.com/menu.pdf', null, 'files.example.com'),
    ]) {
      expect(OcLinks.odd(url), odd, reason: url);
      if (host != null) expect(OcLinks.realHost(OcLinks.uri(url)!), host);
    }
  });

  test('opening one asks first, with where it really goes; an ordinary one doesn’t', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await phone();
    final opened = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('dev.flutter.pigeon.url_launcher_android.UrlLauncherApi.launchUrl', null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (c) async {
      opened.add('${(c.arguments as Map)['url']}');
      return true;
    });
    final d = _Dialogs();
    locator.unregister<DialogService>();
    locator.registerSingleton<DialogService>(d);
    final m = ConversationViewModel(roomId: pm);
    await m.open();
    await m.openUrl('https://mybank.com@other.site/x');
    expect(d.asked, [t('app.link.hidden', {'host': 'other.site'})]);
    expect(opened, isEmpty);
    d.yes = true;
    await m.openUrl('https://mybank.com@other.site/x');
    expect(opened, ['https://mybank.com@other.site/x']);
    await m.openUrl('https://bbc.com');
    expect([d.asked.length, opened.last], [2, 'https://bbc.com']);
    m.dispose();
  });

  test('the settings of a group from before: as they are, and a word when they show people who were hidden', () async {
    await phone(groups: [mine(post: 'admins', links: 'everyone', contact: false, admin: true)]);
    final m = GroupFormViewModel(groupId: gid);
    expect([m.membersPost, m.membersLink, m.contact, m.shows], [false, true, false, false]);
    m.set(() => m.contact = true);
    expect(m.shows, isTrue);
    await groupsAre([mine(contact: false, admin: true, more: {'post': null, 'links': null})]);
    final old = GroupFormViewModel(groupId: gid);
    expect([old.membersPost, old.membersLink, old.contact], [true, false, false]);
    expect(GroupFormViewModel().shows, isFalse, reason: 'nobody is in a new one yet');
  });

  test('the number on Chats: chats with something new, and who waits for my answer; not a muted chat nor a channel', () async {
    await phone(groups: [mine(), {...place(chid, 'member', kind: 'channel'), 'links': 'admins', 'post': 'admins'}]);
    await chat.markSeen(pm);
    final before = chat.waiting;
    final now = DateTime.now().millisecondsSinceEpoch;
    void says(String room, String id) => live.emit({'type': 'msg', 'm': {'id': id, 'by': cleo, 'text': 'hi', 'ts': now, 'room': room, 'reply': null, 'reactions': <String, Object?>{}}});
    says(g, '6b1e9c1c968bc6553d742011');
    says(g, '6b1e9c1c968bc6553d742012');
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(chat.waiting, before + 1, reason: 'one chat, however many messages');
    says('g:$chid', '6b1e9c1c968bc6553d742013');
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(chat.waiting, before + 1);
    live.emit(asks(cleo));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(chat.requests, hasLength(1));
    expect(chat.waiting, before + 2);
    chat.mutedRooms = {g};
    expect(chat.waiting, before + 1);
  });

  test('the notification of a chat request opens the requests', () async {
    await phone();
    final n = NoticeService()..home();
    await n.handle(const MethodCall('open', {'room': NoticeService.requests}));
    expect(nav.log.last, 'push ${Routes.requestsView}');
  });

  testWidgets('on the screen: everything fits, at every size of text', (tester) async {
    screen(tester);
    await tester.runAsync(loadFonts);
    final night = ocPalettes[ocDefaultPalette]!.nightId!;
    Future<void> looks(String name, Widget page, Future<void> Function() then) async {
      for (final (look, palette, text) in [('day', ocDefaultPalette, 1.0), ('night', night, 1.0), ('big', ocDefaultPalette, 2.0)]) {
        await show(tester, page, text: text, palette: palette);
        await then();
        expect(tester.takeException(), isNull, reason: '$name $look');
        await shoot(tester, '$name-$look');
      }
    }

    await tester.runAsync(() => phone(groups: [mine(post: 'admins')]));
    await looks('gate', const ConversationView(roomId: g), () async => expect([find.text(t('groups.gate.adminsOnly')), find.text(t('chat.groupEmptyBody'))], everyElement(findsOneWidget)));
    await tester.runAsync(() async {
      live.emit(asks(cleo));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await looks('list', const ChatListView(), () async => expect(find.descendant(of: find.byType(OcDock), matching: find.byType(OcBadge)), findsOneWidget));
    await looks('new', const GroupFormView(), () async {});
    Future<void> to(Key key) async {
      for (var i = 0; i < 3; i++) {   // (what opens moves the page by itself at first)
        await tester.pump(const Duration(milliseconds: 600));
        await Scrollable.ensureVisible(tester.element(find.byKey(key, skipOffstage: false)), alignment: .4);
      }
      await tester.pump();
    }

    Future<void> tap(Key key) async {
      await to(key);
      await tester.tap(find.byKey(key));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    const write = ValueKey('room.post'), links = ValueKey('room.links'), meet = ValueKey('room.contact');
    await looks('new-open', const GroupFormView(), () async {
      await tap(const ValueKey('room.settings'));
      await to(links);
      expect(find.byKey(links), findsOneWidget);
    });
    await tester.runAsync(() => phone(groups: [mine(contact: false, admin: true)]));
    await looks('settings', const GroupFormView(groupId: gid), () async {
      await tap(meet);
      await tap(write);
      expect(find.byKey(links), findsNothing, reason: 'who can’t write can’t send a link');
    });
    await close(tester);
  });
}
