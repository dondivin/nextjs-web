// "I press Create and nothing happens": a form goes to its first wrong field, wherever it is on the page.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:talkbie/ui/common/theme/oc_palettes.g.dart';
import 'package:talkbie/ui/common/theme/oc_style.dart';
import 'package:talkbie/ui/common/theme/oc_theme.dart';
import 'package:talkbie/ui/views/join_questions/join_questions_view.dart';
import 'package:talkbie/ui/views/channel_form/channel_form_view.dart';
import 'package:talkbie/ui/views/group_form/group_form_view.dart';
import 'package:talkbie/ui/widgets/common/widgets.dart';

import '../viewmodels/groups_test.dart' show gid, member, other, t;
import '../tool/render_store_test.dart' show loadFonts;

void main() {
  Future<void> open(WidgetTester tester, Widget page, {bool still = false}) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await loadFonts();
      await member();
    });
    await tester.pumpWidget(RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: StackedService.navigatorKey,
        theme: OcTheme.build(ocPalettes[Platform.environment['NIGHT'] == null ? ocDefaultPalette : ocPalettes[ocDefaultPalette]!.nightId!]!, OcStyle.fromId(ocDefaultStyle)),
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: still), child: child!),
        home: page,
      ),
    ));
    await tester.pumpAndSettle();
  }

  // (to look at it: SHOTS=/some/folder [NIGHT=1])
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

  ScrollPosition page(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable).first).position;
  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;
  bool focused(WidgetTester tester, Finder field) => tester.widget<EditableText>(find.descendant(of: field, matching: find.byType(EditableText))).focusNode.hasFocus;
  const name = ValueKey('room.name');

  testWidgets('create: no name → glides up to it, shows why, and the keyboard is ready', (tester) async {
    await open(tester, const GroupFormView());
    await shot(tester, 'group');
    expect(find.text(t('rooms.join.open')), findsNothing, reason: 'the settings are folded');
    await tester.ensureVisible(find.byKey(const ValueKey('room.settings'), skipOffstage: false));
    await tester.tap(find.byKey(const ValueKey('room.settings'), skipOffstage: false));
    await tester.pumpAndSettle();
    await shot(tester, 'settings-open');
    final list = page(tester);
    list.jumpTo(list.maxScrollExtent);
    await tester.pumpAndSettle();
    final from = list.pixels;
    await tester.tap(find.text(t('rooms.create')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 250));
    expect(list.pixels, allOf(lessThan(from), greaterThan(0)), reason: 'on its way, not a jump');
    await tester.pumpAndSettle();
    expect(find.text(t('rooms.err.name')), findsOneWidget);
    expect(top(tester, find.byKey(name)), inInclusiveRange(60, 400));
    expect(focused(tester, find.byKey(name)), isTrue);
    await shot(tester, 'name-missing');
    // once more, from the bottom: it goes there again though the error is the same
    FocusManager.instance.primaryFocus?.unfocus();
    list.jumpTo(list.maxScrollExtent);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('rooms.create')));
    await tester.pumpAndSettle();
    expect(top(tester, find.byKey(name)), inInclusiveRange(60, 400));
  });

  testWidgets('create: a wrong question in the folded settings → they open and the page goes down to it', (tester) async {
    await open(tester, const GroupFormView());
    await tester.enterText(find.byKey(name), 'Family');
    final fold = find.byKey(const ValueKey('room.settings'), skipOffstage: false);
    await tester.ensureVisible(fold);
    await tester.tap(fold);
    await tester.pumpAndSettle();
    final add = find.text(t('app.qAdd'), skipOffstage: false);
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.ensureVisible(fold);
    await tester.pumpAndSettle();
    await tester.tap(fold);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('q0.text')), findsNothing);
    await tester.tap(find.text(t('rooms.create')));
    await tester.pumpAndSettle();
    expect(top(tester, find.byKey(const ValueKey('q0.text'))), inInclusiveRange(60, 500));
    expect(focused(tester, find.byKey(const ValueKey('q0.text'))), isTrue);
    expect(find.text(t('rooms.err.q.text', {'n': 1})), findsOneWidget, reason: 'the cursor in it does not wipe the error');
    await shot(tester, 'question-wrong');
  });

  testWidgets('with reduce motion it is there at once', (tester) async {
    await open(tester, const GroupFormView(groupId: gid), still: true);
    await tester.enterText(find.byKey(name), '');
    FocusManager.instance.primaryFocus?.unfocus();
    final list = page(tester)..jumpTo(page(tester).maxScrollExtent);
    await tester.pump();
    await tester.tap(find.text(t('rooms.save')));
    await tester.pump();
    await tester.pump();
    expect(top(tester, find.byKey(name)), inInclusiveRange(60, 400));
    expect(list.pixels, lessThan(list.maxScrollExtent));
  });

  testWidgets('a field in view already stays where it is', (tester) async {
    await open(tester, const ChannelFormView());
    await shot(tester, 'channel');
    await tester.tap(find.text(t('rooms.create')));
    await tester.pumpAndSettle();
    expect(page(tester).pixels, 0);
    expect(focused(tester, find.byKey(name)), isTrue);
  });

  testWidgets('a question with choices to tap is found too', (tester) async {
    await open(tester, const JoinQuestionsView(groupId: other));
    final list = page(tester)..jumpTo(page(tester).maxScrollExtent);
    await tester.pump();
    await tester.tap(find.byType(OcButton).last);
    await tester.pumpAndSettle();
    expect(find.text(t('rooms.err.q.required')), findsOneWidget);
    expect(list.pixels, lessThanOrEqualTo(list.maxScrollExtent));
    expect(top(tester, find.textContaining('Which block?')), greaterThan(56));
  });

  testWidgets('a picture chosen just now shows at once, with Change and Remove', (tester) async {
    late final ui.Image red;
    late final List<int> png;
    await tester.runAsync(() async {
      final r = ui.PictureRecorder();
      Canvas(r).drawColor(Colors.red, BlendMode.src);
      red = await r.endRecording().toImage(8, 8);
      png = (await red.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    await open(tester, const ChannelFormView());
    expect(find.text(t('rooms.photoAdd')), findsOneWidget);
    await tester.pumpWidget(MaterialApp(
      theme: OcTheme.build(ocPalettes[ocDefaultPalette]!, OcStyle.fromId(ocDefaultStyle)),
      home: Scaffold(
        body: OcPictureEdit(picture: OcAvatar(name: 'Family', fresh: MemoryImage(Uint8List.fromList(png)), size: 96), has: true, add: 'Add', change: 'Change', remove: 'Remove', onPick: () {}, onRemove: () {}),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('FA'), findsNothing);
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
    expect(find.text('Add'), findsNothing);
  });

  test('every page of a form with errors under its fields goes to the wrong one (OcPage(wrong: m.wrong))', () {
    final missing = [
      for (final f in Directory('lib/ui/views').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('_view.dart'))
          if (f.readAsStringSync() case final code when code.contains(RegExp(r'\bm\.errors\[')) && !code.contains('wrong: m.wrong')) f.path,
    ];
    expect(missing, isEmpty);
  });
}
