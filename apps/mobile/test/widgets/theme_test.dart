import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/ui/common/theme/oc_palettes.g.dart';
import 'package:oddsclub/ui/common/theme/oc_style.dart';
import 'package:oddsclub/ui/common/theme/oc_surfaces.dart';
import 'package:oddsclub/ui/common/theme/oc_theme.dart';
import 'package:oddsclub/ui/common/theme/oc_type.dart';
import 'package:oddsclub/ui/widgets/common/widgets.dart';

/// Every shared widget, in one column.
Widget sampler() => ListView(children: [
      const OcHeader(title: 'Chats', subtitle: '3 online'),
      OcButton(label: 'Join the room', onTap: () {}),
      const OcButton(label: 'Busy', busy: true),
      OcButton(label: 'Leave', kind: OcButtonKind.danger, onTap: () {}),
      OcIconButton(icon: Icons.search, label: 'Search', onTap: () {}, badge: const OcBadge(count: 120)),
      OcChip(label: 'All', selected: true, onTap: () {}),
      const OcTextField(label: 'Password', secret: true, error: 'Too short'),
      OcSearchField(controller: TextEditingController(text: 'ana'), hint: 'Search'),
      const OcListRow(leading: OcAvatar(name: 'Ana Ruiz', online: true, story: true), title: 'Ana', subtitle: 'hi', meta: '20:14', trailing: OcBadge(count: 2)),
      OcSwitch(value: true, onChanged: (_) {}),
      const OcLiveTag(text: "LIVE 67'"),
      const OcSkeleton(child: OcSkeletonRow()),
      const OcBubble(mine: true, text: 'Goal!', time: '20:14'),
      const OcBubble(mine: false, author: 'Ben', text: 'Yes', time: '20:15'),
      const OcEmptyState(icon: Icons.forum_outlined, title: 'Nothing yet'),
    ]);

Widget host(Widget child, {String palette = ocDefaultPalette, OcStyle style = OcStyle.flat, bool still = true}) => MediaQuery(
      data: MediaQueryData(size: const Size(390, 844), disableAnimations: still),
      child: MaterialApp(theme: OcTheme.build(ocPalettes[palette]!, style), home: Scaffold(body: OcBackground(child: child))),
    );

void main() {
  setUpAll(() => OcType.useGoogleFonts = false);

  test('palettes: every theme has its night version, the picker lists known ids', () {
    expect(ocPalettes[ocDefaultPalette], isNotNull);
    for (final id in ocPickerOrder) {
      expect(ocPalettes[id], isNotNull, reason: id);
    }
    for (final p in ocPalettes.values) {
      if (p.nightId != null) expect(ocPalettes[p.nightId], isNotNull, reason: '${p.id} → ${p.nightId}');
    }
  });

  test('styles: ids round-trip, glass styles blur the cards', () {
    for (final s in OcStyle.values) {
      expect(OcStyle.fromId(s.id), s);
    }
    final p = ocPalettes[ocDefaultPalette]!;
    expect(ocSurfaceLook(p, OcStyle.glass, OcSurfaceKind.card).blur, greaterThan(0));
    expect(ocSurfaceLook(p, OcStyle.flat, OcSurfaceKind.card).blur, 0);
  });

  testWidgets('every widget builds in every theme × style without errors', (tester) async {
    for (final palette in ocPalettes.keys) {
      for (final style in OcStyle.values) {
        await tester.pumpWidget(host(sampler(), palette: palette, style: style));
        expect(tester.takeException(), isNull, reason: '$palette / ${style.id}');
      }
    }
  });

  testWidgets('dock: picked item shows its label, taps select', (tester) async {
    var picked = 0;
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, set) => Align(
        alignment: Alignment.bottomCenter,
        child: OcDock(
          index: picked,
          onSelect: (i) => set(() => picked = i),
          items: const [OcDockItem(icon: Icons.chat_bubble_outline, label: 'Chats'), OcDockItem(icon: Icons.call_outlined, label: 'Calls')],
        ),
      ),
    ), still: false));
    expect(find.text('Chats'), findsOneWidget);
    expect(find.text('Calls'), findsNothing);
    final pill = find.byKey(const Key('dock-pill'));
    await tester.tap(find.byIcon(Icons.call_outlined));
    await tester.pumpAndSettle();
    expect(picked, 1);
    expect(find.text('Calls'), findsOneWidget);
    final end = tester.getRect(pill);
    expect(end.contains(tester.getCenter(find.byIcon(Icons.call_outlined))), isTrue, reason: 'the pill sits on Calls now');
    expect(end.contains(tester.getCenter(find.byIcon(Icons.chat_bubble_outline))), isFalse);

    // back to Chats: one pill travels, stretching on the way (front edge first), never jumping
    await tester.tap(find.byIcon(Icons.chat_bubble_outline));
    final seen = <Rect>[];
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 45));
      seen.add(tester.getRect(pill));
    }
    await tester.pumpAndSettle();
    expect(seen.where((r) => r.left < end.left - 1 && r.left > tester.getRect(pill).left + 1), isNotEmpty, reason: 'it passes through the middle');
    expect(seen.map((r) => r.width).reduce((a, b) => a > b ? a : b), greaterThan(end.width + 8), reason: 'it stretches');
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i].left, lessThanOrEqualTo(seen[i - 1].left + .5), reason: 'it only moves toward Chats');
    }
    expect(find.byKey(const Key('dock-pill')), findsOneWidget);
    expect(find.text('Calls'), findsNothing);
  });

  testWidgets('dock follows the finger: half a swipe puts the pill half way, stretched; letting go lands it', (tester) async {
    var picked = 0;
    final swipe = ValueNotifier<double?>(null);
    addTearDown(swipe.dispose);
    const items = [OcDockItem(icon: Icons.chat_bubble_outline, label: 'Chats'), OcDockItem(icon: Icons.call_outlined, label: 'Calls')];
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, set) => Column(children: [
        Expanded(
          child: OcSwipePages(index: picked, onChanged: (i) => set(() => picked = i), position: swipe, children: const [
            ColoredBox(key: Key('page-0'), color: Colors.red),
            ColoredBox(key: Key('page-1'), color: Colors.blue),
          ]),
        ),
        OcDock(index: picked, onSelect: (i) => set(() => picked = i), swipe: swipe, items: items),
      ]),
    ), still: false));
    final pill = find.byKey(const Key('dock-pill'));
    final rest = tester.getRect(pill);

    // a finger drags the pages a little more than half way (and holds)
    final finger = await tester.startGesture(const Offset(780, 300));
    for (var i = 0; i < 80 && (swipe.value ?? 0) < .55; i++) {
      await finger.moveBy(const Offset(-10, 0));
      await tester.pump();
    }
    final mid = tester.getRect(pill);
    expect(swipe.value, inExclusiveRange(.5, .7));
    expect(picked, 1, reason: 'past half way the new page counts');
    expect(mid.contains(tester.getCenter(find.byIcon(Icons.call_outlined))), isTrue, reason: 'the front edge has reached Calls');
    expect(mid.left, lessThan(tester.getCenter(find.byIcon(Icons.call_outlined)).dx - 30), reason: 'the back edge trails behind');
    expect(mid.width, greaterThan(rest.width + 10), reason: 'stretched between the two');
    // dragging back moves it back: the pill is where the finger is, not running on its own
    await finger.moveBy(const Offset(80, 0));
    await tester.pump();
    expect(tester.getRect(pill).right, lessThan(mid.right));
    expect(swipe.value, lessThan(.55));

    // letting go: the pages settle on Calls and the pill lands on it
    await finger.moveBy(const Offset(-240, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(picked, 1);
    expect(swipe.value, 1);
    expect(find.text('Calls'), findsOneWidget);
    expect(tester.getRect(pill).contains(tester.getCenter(find.byIcon(Icons.chat_bubble_outline))), isFalse, reason: 'landed on Calls');
  });

  testWidgets('secret field toggles, switch reports', (tester) async {
    var on = false;
    await tester.pumpWidget(host(Column(children: [const OcTextField(secret: true), OcSwitch(value: on, onChanged: (v) => on = v)])));
    expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);
    await tester.tap(find.byType(OcSwitch));
    expect(on, isTrue);
  });
}
