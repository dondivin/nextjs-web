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
    )));
    expect(find.text('Chats'), findsOneWidget);
    expect(find.text('Calls'), findsNothing);
    await tester.tap(find.byIcon(Icons.call_outlined));
    await tester.pumpAndSettle();
    expect(picked, 1);
    expect(find.text('Calls'), findsOneWidget);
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
