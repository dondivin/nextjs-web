import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/channel_form/channel_form_view.dart';
import 'package:talkbie/ui/views/group_form/group_form_view.dart';
import 'package:talkbie/ui/views/group_info/group_info_view.dart';
import 'package:talkbie/ui/views/new_group/new_group_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../tool/render_store_test.dart' show loadFonts;
import '../viewmodels/groups_test.dart' show ben, channelId, gid, member, t;

/// A group and a channel are two things: each has its own page, with only what fits it, in its own words.
/// (to look at them: SHOTS=/some/folder [NIGHT=1])
void main() {
  Future<void> open(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await loadFonts();
      await member();
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: StackedService.navigatorKey,
        theme: OcTheme.build(ocPalettes[Platform.environment['NIGHT'] == null ? ocDefaultPalette : ocPalettes[ocDefaultPalette]!.nightId!]!, OcStyle.fromId(ocDefaultStyle)),
        home: page,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    await tester.runAsync(() async {
      final img = await tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot'))).toImage(pixelRatio: 1.5);
      File('$out/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Finder text(String key) => find.text(t(key), skipOffstage: false);
  const fold = ValueKey('room.settings');

  testWidgets('who is in it: a tap chooses someone, they come to the top softly, and a tap there takes them out', (tester) async {
    await open(tester, const NewGroupView());
    expect(text('rooms.peopleSkip'), findsOneWidget);
    await tester.tap(find.byKey(const Key('group-$ben')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final row = find.ancestor(of: find.byKey(const Key('group-chosen')), matching: find.byType(OcComing)).first;
    final part = tester.getSize(row).height;
    await tester.pumpAndSettle();
    expect(part, allOf(greaterThan(0), lessThan(tester.getSize(row).height)), reason: 'its room opens, it does not jump');
    expect(find.text(t('rooms.peopleNext', {'n': 1})), findsOneWidget);
    expect(text('rooms.peopleSkip'), findsNothing);
    await shot(tester, 'chosen');
    final out = find.bySemanticsLabel(t('rooms.peopleOut', {'name': 'Ben Test'}));
    expect(out, findsOneWidget);
    await tester.tap(out);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('group-chosen')), findsNothing);
    expect(text('rooms.peopleSkip'), findsOneWidget);
  });

  testWidgets('a new group: the chosen people are seen (not greyed), and its settings are those of a group', (tester) async {
    await open(tester, const GroupFormView(people: [ben]));
    final person = find.descendant(of: find.byKey(const Key('group-people')), matching: find.byType(OcAvatar));
    expect(person, findsOneWidget);
    expect(find.ancestor(of: person, matching: find.byType(OcPressable)), findsNothing);
    await shot(tester, 'group');
    await tester.tap(find.byKey(fold));
    await tester.pumpAndSettle();
    await shot(tester, 'group-open');
    for (final k in ['rooms.e2ee', 'rooms.post', 'rooms.links', 'rooms.meet', 'app.questions', 'rooms.words', 'rooms.vis', 'rooms.join']) {
      expect(text(k), findsWidgets, reason: k);
    }
    expect(find.byType(OcSegmented), findsNothing, reason: 'nothing to choose between a group and a channel');
  });

  testWidgets('a new channel: only what fits a channel, in its words', (tester) async {
    await open(tester, const ChannelFormView());
    await tester.tap(find.byKey(fold));
    await tester.pumpAndSettle();
    await shot(tester, 'channel-open');
    for (final k in ['rooms.vis.channel', 'rooms.join.channel', 'rooms.forward', 'rooms.preview.channel']) {
      expect(text(k), findsWidgets, reason: k);
    }
    for (final k in ['rooms.e2ee', 'rooms.post', 'rooms.links', 'rooms.meet', 'app.questions', 'app.questions.channel', 'rooms.words', 'rooms.rules.channel', 'rooms.vis', 'rooms.join']) {
      expect(text(k), findsNothing, reason: k);
    }
  });

  testWidgets('the info page: followers of a channel, members of a group', (tester) async {
    await open(tester, const GroupInfoView(groupId: channelId));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    await shot(tester, 'channel-info');
    expect(find.textContaining('3 followers'), findsOneWidget);
    expect(text('rooms.youOwn.channel'), findsOneWidget);
    expect(text('groups.rulesTitle.channel'), findsOneWidget);
    expect(text('rooms.members.channel'), findsOneWidget);
    expect(text('rooms.members'), findsNothing);
    await open(tester, const GroupInfoView(groupId: gid));
    expect(find.textContaining('3 members'), findsOneWidget);
    expect(text('rooms.youOwn'), findsOneWidget);
  });
}
