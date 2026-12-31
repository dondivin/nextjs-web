// The map: places and points agree, the right pictures are asked for, a finger moves it, its credit is always there.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talkbie/models/place.dart';
import 'package:talkbie/services/api/generated/api_models.g.dart';
import 'package:talkbie/services/picture_service.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../helpers/oc_test_services.dart';

const source = ApiConfigMaps(url: 'https://maps.test/{z}/{x}/{y}{r}.png', credit: '© OpenStreetMap contributors', zoom: 19);
const plain = ApiConfigMaps(url: 'https://maps.test/{z}/{x}/{y}.png', credit: '© OpenStreetMap contributors', zoom: 19);
const paris = OcPlace(lat: 48.8584, lng: 2.2945);

void main() {
  test('a place and its point on the map', () {
    for (final p in const [paris, OcPlace(lat: -1.95012, lng: 30.06124), OcPlace(lat: 0, lng: 0), OcPlace(lat: 80, lng: -179.5)]) {
      final back = OcMapEye.placeAt(OcMapEye.flat(p));
      expect([back.lat, back.lng], [closeTo(p.lat, .00002), closeTo(p.lng, .00002)]);
    }
    // (as openstreetmap.org has it: 16/33185/22545)
    final at = OcMapEye.flat(paris) * 65536;
    expect([at.dx.floor(), at.dy.floor()], [33185, 22545]);
    expect(OcMapEye.metre(0, 0) * 40075016.7, closeTo(256, .001));
  });

  Future<void> show(WidgetTester t, Widget w) async {
    await t.pumpWidget(MaterialApp(theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.flat), home: Scaffold(body: Center(child: w))));
    await t.pump();
  }

  List<String> asked(WidgetTester t) => [for (final i in t.widgetList<Image>(find.byType(Image))) if (i.image case OcKeptPicture(:final url)) url];

  testWidgets('in a message: only the pictures it needs, the pin on the place, the credit', (t) async {
    await t.runAsync(setUpServices);
    await show(t, const OcMap.still(source: plain, label: 'Location', pin: paris, size: Size(260, 150)));
    final urls = asked(t);
    expect(urls, contains('https://maps.test/16/33185/22545.png'));
    expect(urls.length, lessThanOrEqualTo(6));
    expect(urls.every((u) => u.startsWith('https://maps.test/16/')), isTrue);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    final map = t.getRect(find.byType(OcMap)), pin = t.getRect(find.byIcon(Icons.location_on_rounded));
    expect([pin.center.dx, pin.top + pin.height * 22 / 24], [closeTo(map.center.dx, .1), closeTo(map.center.dy, .1)]);
  });

  testWidgets('a finger moves it; two taps come closer and stay on the pin; a sharp service gets sharp pictures', (t) async {
    await t.runAsync(setUpServices);
    final eye = OcMapEye(at: paris, zoom: 16), said = <String>[];
    addTearDown(eye.dispose);
    await show(t, SizedBox(width: 300, height: 300, child: OcMap(eye: eye, source: source, label: 'Map', aim: true, onMove: () => said.add('move'), onMoved: () => said.add('moved'), onCredit: () => said.add('credit'))));
    expect(asked(t), contains('https://maps.test/16/33185/22545@2x.png'));
    await t.timedDrag(find.byType(OcMap), const Offset(-100, 0), const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(said, ['move', 'moved']);
    expect(eye.place.lat, closeTo(paris.lat, .0001));
    // (100 points at zoom 16, a little less for the start of the drag)
    expect(eye.place.lng - paris.lng, closeTo(100 * 360 / (256 * 65536), .0006));
    final was = eye.place;
    await t.tapAt(t.getCenter(find.byType(OcMap)) + const Offset(80, 40));
    await t.pump(const Duration(milliseconds: 80));
    await t.tapAt(t.getCenter(find.byType(OcMap)) + const Offset(80, 40));
    await t.pumpAndSettle();
    expect([eye.zoom, eye.place.lat, eye.place.lng, said.length], [closeTo(17, .001), closeTo(was.lat, .0001), closeTo(was.lng, .0001), 2]);
    eye.go(const OcPlace(lat: 40, lng: 10));
    await t.pumpAndSettle();
    expect([eye.place.lat, eye.zoom], [closeTo(40, .0001), OcMapEye.near]);
    await t.tap(find.text('© OpenStreetMap contributors'));
    await t.pump(const Duration(milliseconds: 400));
    expect(said.last, 'credit');
  });
}
