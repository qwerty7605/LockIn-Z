import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/choice_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  Future<void> show(
    WidgetTester tester, {
    double width = 320,
    double words = 1,
    List<String> choices = const ['This week', 'This month', 'This year'],
  }) async {
    var picked = choices.first;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: words,
          maxScaleFactor: words,
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: StatefulBuilder(
                builder: (context, setState) => ChoiceBar(
                  choices: {for (final choice in choices) choice: choice},
                  picked: picked,
                  onPicked: (choice) => setState(() => picked = choice),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Where the bar and each of its words are.
  List<Rect> places(WidgetTester tester) => [
    tester.getRect(find.byType(SegmentedButton<String>)),
    for (final text in tester.widgetList<Text>(find.byType(Text)))
      tester.getRect(find.text(text.data!)),
  ];

  testWidgets('picking another moves nothing and changes no size', (
    tester,
  ) async {
    await show(tester);
    final before = places(tester);
    for (final choice in ['This month', 'This year', 'This week']) {
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SegmentedButton<String>>(
              find.byType(SegmentedButton<String>),
            )
            .selected,
        {choice},
      );
      expect(places(tester), before, reason: choice);
    }
  });

  testWidgets('fills its width in equal parts, with the words in the middle', (
    tester,
  ) async {
    await show(tester);
    final [bar, first, second, third] = places(tester);
    expect(bar.width, 320);
    expect(first.center.dx - bar.left, closeTo(320 / 6, 1));
    expect(second.center.dx, closeTo(bar.center.dx, 1));
    expect(bar.right - third.center.dx, closeTo(320 / 6, 1));
  });

  testWidgets('keeps the biggest words on one line, inside their part', (
    tester,
  ) async {
    await show(tester, words: 2, width: 288);
    final [bar, first, second, third] = places(tester);
    expect(tester.takeException(), isNull);
    expect(first.right, lessThan(bar.left + 96));
    expect(second.right, lessThan(bar.left + 192));
    expect(third.right, lessThan(bar.right));
    // All alike, so none looks more important.
    expect(first.height, second.height);
    expect(first.height, third.height);
  });

  testWidgets('words that fit are as big as the user has them', (tester) async {
    await show(tester, words: 1.3, choices: ['Monday', 'Sunday']);
    final element = tester.element(find.text('Monday'));
    expect(MediaQuery.textScalerOf(element).scale(10), closeTo(13, 0.01));
  });
}
