import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A photo or video that has the screen (editors, viewers) is never shown with its corners cut (owner's rule).
void expectStraight(WidgetTester t, Finder picture) {
  expect(picture, findsOneWidget);
  final cut = t
      .widgetList<ClipRRect>(find.ancestor(of: picture, matching: find.byType(ClipRRect)))
      .where((c) => c.borderRadius != BorderRadius.zero);
  expect(cut, isEmpty, reason: 'round corners on a full-screen picture');
}
