// Sending where I am, and sending a TalkBie contact.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/app/app.locator.dart';
import 'package:oddsclub/app/app.router.dart';
import 'package:oddsclub/constants/oc_storage_keys.dart';
import 'package:oddsclub/models/place.dart';
import 'package:oddsclub/services/api/generated/api_models.g.dart';
import 'package:oddsclub/services/chat_service.dart';
import 'package:oddsclub/services/config_service.dart';
import 'package:oddsclub/services/menu_service.dart';
import 'package:oddsclub/services/permission_service.dart';
import 'package:oddsclub/services/place_service.dart';
import 'package:oddsclub/services/session_service.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/views/contact_pick/contact_pick_view.dart';
import 'package:oddsclub/ui/views/conversation/conversation_viewmodel.dart';
import 'package:oddsclub/ui/views/place_send/place_send_view.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const me = '6b1e9be452f3730f6bbe9be4', ben = '6b1e9be452f3730f6bbe9bf2', cleo = '6b1e9be452f3730f6bbe9bf3', id = '6b1e9c1c968bc6553d7415aa', pm = 'pm:$ben';
const link = 'https://maps.google.com/?q=-1.95012,30.06124';

Map<String, Object?> wire(Map<String, Object?> extra, {String text = 'x'}) =>
    {'id': id, 'by': ben, 'text': text, 'ts': DateTime.now().millisecondsSinceEpoch, 'room': 'pm:${me}_$ben', 'reply': null, 'reactions': <String, Object?>{}, 'up': 1, ...extra};

typedef Phone = ({FakeServer server, FakeNavigation nav, FakeLive live, ChatService chat, String Function(String, [Map<String, Object>]) t});

Future<Phone> phone() async {
  final s = await setUpServices(secrets: {OcStorageKeys.token: 't', OcStorageKeys.name: 'Ana Test'});
  await locator<ConfigService>().load();
  await locator<SessionService>().restore();
  final chat = locator<ChatService>()..attach();
  final h = fixture('hello_member.json');
  (h['pms'] as List).add({...(h['pms'] as List).first as Map<String, Object?>, 'uid': cleo});
  (h['profiles'] as Map)[cleo] = <String, Object?>{'name': 'Cleo Test', 'username': 'cleo_t'};
  s.live.emit(h);
  await settled();
  for (final p in ['receipt', 'presence']) {
    s.server.on('/chat-api/$p', (_) => {'ok': true});
  }
  s.server.on('/chat-api/send', (_) => {'id': id});
  return (server: s.server, nav: s.nav, live: s.live, chat: chat, t: locator<ConfigService>().t);
}

void main() {
  List<Map<String, Object?>> sends(Phone x) => [for (final c in x.server.calls) if (c.$1 == '/chat-api/send') c.$2];
  FakePlaces places() => locator<PlaceService>() as FakePlaces;

  group('a place', () {
    test('from another phone: checked, rounded, or nothing', () {
      expect(OcPlace.parse({'lat': -1.9501234567, 'lng': 30.0612399, 'acc': 11.6, 'name': ' Kimironko \n market '})!.toJson(), {'lat': -1.95012, 'lng': 30.06124, 'acc': 12, 'name': 'Kimironko market'});
      for (final bad in <Object?>[null, 'x', <String, Object?>{}, {'lat': 91, 'lng': 0}, {'lat': 0, 'lng': 181}, {'lat': double.nan, 'lng': 0}, {'lat': '1', 'lng': 2}]) {
        expect(OcPlace.parse(bad), isNull, reason: '$bad');
      }
      expect(OcPlace.parse({'lat': 1, 'lng': 2, 'acc': -5, 'name': 7})!.toJson(), {'lat': 1.0, 'lng': 2.0});
      expect(OcPlace.parse({'lat': 1, 'lng': 2, 'name': 'n' * 5000})!.name, hasLength(100));
    });

    test('what is written: the coordinates, the distance, the text for older apps', () {
      const p = OcPlace(lat: -1.95012, lng: 30, name: 'Kimironko');
      expect([p.coordinates, p.text], ['-1.95012, 30', 'Kimironko\nhttps://maps.google.com/?q=-1.95012,30']);
      expect(const OcPlace(lat: 0, lng: 100).coordinates, '0, 100');
      expect([OcPlace.metres(12), OcPlace.metres(1200), OcPlace.metres(2000), OcPlace.metres(25400)], ['12 m', '1.2 km', '2 km', '25 km']);
    });

    test('a quote says its name, not the link; other texts stay', () {
      expect([OcPlace.quoted('Kimironko\n$link', 'Location'), OcPlace.quoted(link, 'Location'), OcPlace.quoted('look $link', 'Location'), OcPlace.quoted('hello', 'Location')], ['Kimironko', 'Location', 'look $link', 'hello']);
    });

    test('the phone\'s maps: its name goes along, whatever is in it; the web when there is no app', () {
      const p = OcPlace(lat: -1.95012, lng: 30.06124, name: 'Bar (new) & café');
      expect(p.maps(iPhone: false).map((u) => '$u'), ['geo:-1.95012,30.06124?q=-1.95012%2C30.06124(Bar%20%20new%20%20%26%20caf%C3%A9)', 'https://www.google.com/maps/search/?api=1&query=-1.95012%2C30.06124']);
      final i = p.maps(iPhone: true).first;
      expect([i.host, i.queryParameters], ['maps.apple.com', {'ll': '-1.95012,30.06124', 'q': 'Bar (new) & café'}]);
    });
  });

  group('sending where I am', () {
    test('the page: found, the street as its name; what I type stays; the chat rules hold', () async {
      final x = await phone();
      final m = PlaceSendViewModel(room: pm);
      await m.find();
      expect([m.place!.coordinates, m.name.text, m.inGroup], ['-1.95012, 30.06124', 'KG 11 Ave, Kigali', false]);
      m.name.text = 'Call +250 788 123 456';
      m.typed('');
      m.send();
      expect(m.refusal, x.t('rule.phones'));
      m.name.text = 'My place';
      m.typed('');
      await m.find();
      expect(m.name.text, 'My place', reason: 'looking again does not write over it');
      m.send();
      expect(x.nav.log.last, startsWith('back'));
      m.dispose();
    });

    test('not found, or location is off: said, and tried again', () async {
      await phone();
      final m = PlaceSendViewModel(room: pm);
      places()
        ..next = null
        ..problem = OcPlaceProblem.off;
      await m.find();
      expect([m.place, m.problem], [null, OcPlaceProblem.off]);
      m.send();
      places()
        ..next = const OcPlace(lat: 1, lng: 2)
        ..name = null;
      await m.find();
      expect([m.problem, m.place!.coordinates, m.name.text], [null, '1, 2', '']);
      m.dispose();
    });

    test('from the attach menu: at once in the chat, then sent; a tap opens the maps', () async {
      final x = await phone();
      (locator<MenuService>() as FakeMenus).next = 'place';
      x.nav.results[Routes.placeSendView] = const OcPlace(lat: -1.95012, lng: 30.06124, acc: 12, name: 'Kimironko');
      final m = ConversationViewModel(roomId: pm);
      await m.attach();
      final sent = x.chat.messages(pm).last, body = sends(x).single;
      expect([body['loc'], body['text']], [{'lat': -1.95012, 'lng': 30.06124, 'acc': 12, 'name': 'Kimironko'}, 'Kimironko\n$link']);
      expect([OcPlace.of(sent)!.name, x.chat.messagePreview(sent)], ['Kimironko', 'Location: Kimironko']);
      await m.openPlace(OcPlace.of(sent)!);
      expect(places().opened.single.coordinates, '-1.95012, 30.06124');
      m.dispose();
    });

    test('without the permission nothing is looked up or sent', () async {
      final x = await phone();
      (locator<PermissionService>() as FakePermissions).states[OcPermission.location] = OcPermissionState.blocked;
      (locator<MenuService>() as FakeMenus).next = 'place';
      final m = ConversationViewModel(roomId: pm);
      await m.attach();
      expect(sends(x), isEmpty);
      expect(x.nav.log.where((l) => l.contains(Routes.placeSendView)), isEmpty);
      m.dispose();
    });

    test('where: private chats; not the lounge or the help chat; and it is not edited, forwarded or saved', () async {
      final x = await phone();
      expect([x.chat.canSendPlace(pm), x.chat.canSendPlace('lounge'), x.chat.canSendPlace('support')], [true, false, false]);
      x.live.emit({'type': 'msg', 'm': wire({'loc': {'lat': 1, 'lng': 2}}, text: link)});
      await settled();
      final m = ConversationViewModel(roomId: pm), msg = x.chat.messages(pm).firstWhere((m) => m.id == id);
      final can = m.actions(msg).map((a) => a.id);
      expect(can, contains('reply'));
      for (final no in ['edit', 'forward', 'save']) {
        expect(can, isNot(contains(no)));
      }
      m.dispose();
    });
  });

  group('a contact', () {
    test('the page: me and my contacts, not the person I am writing to; one at a time', () async {
      final x = await phone();
      final m = ContactPickViewModel(room: pm);
      expect([m.me, m.people], [me, [cleo]]);
      m.query.text = '@cle';
      expect(m.people, [cleo]);
      m.pick(cleo);
      m.pick(me);
      expect(m.picked, me);
      m.pick(me);
      expect(m.picked, isNull);
      m.dispose();
      expect(x.nav.log, isEmpty);
    });

    test('sent, shown as they are now, and a tap opens their page', () async {
      final x = await phone();
      (locator<MenuService>() as FakeMenus).next = 'contact';
      x.nav.results[Routes.contactPickView] = cleo;
      final m = ConversationViewModel(roomId: pm);
      await m.attach();
      final sent = x.chat.messages(pm).last, body = sends(x).single;
      expect([body['contact'], body['text']], [{'uid': cleo}, 'Cleo Test (@cleo_t)']);
      expect([m.contactOf(sent).name, m.contactOf(sent).handle, x.chat.messagePreview(sent)], ['Cleo Test', '@cleo_t', 'Contact: Cleo Test (@cleo_t)']);
      await m.openContact(sent);
      expect(x.nav.log.last, contains(Routes.personView));
      m.dispose();
    });

    test('someone this phone does not know yet: the name that came with the message', () async {
      await phone();
      final m = ConversationViewModel(roomId: pm);
      expect(m.contactOf(ApiMessage.fromJson(wire({'contact': {'uid': '6b1e9be452f3730f6bbe9bff'}}, text: 'Dan (@dan)'))).name, 'Dan (@dan)');
      m.dispose();
    });
  });

  testWidgets('the cards: the whole card and its line can be tapped', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat),
      home: Scaffold(
        body: Column(children: [
          OcBubble(
            mine: false, time: '20:14',
            media: OcPlaceCard(title: 'Kimironko', lines: const ['1, 2'], onTap: () => taps++),
            foot: OcBubbleAction(label: 'Open in Maps', onTap: () => taps++),
          ),
          OcBubble(mine: true, time: '20:15', media: OcContactCard(name: 'Cleo Test', handle: '@cleo_t', onTap: () => taps++)),
        ]),
      ),
    ));
    for (final s in ['Kimironko', 'Open in Maps', '@cleo_t']) {
      await tester.tap(find.text(s));
    }
    expect(taps, 3);
  });
}
