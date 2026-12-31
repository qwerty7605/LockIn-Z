import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lockin_z/ui/core/title_name.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  Future<void> show(WidgetTester tester, String name, {double words = 1}) {
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = words;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          appBar: AppBar(
            title: TitleName(name),
            actions: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
            ],
          ),
        ),
      ),
    );
  }

  RenderParagraph title(WidgetTester tester, String name) =>
      tester.renderObject(find.text(name, findRichText: true));

  Finder rest(String name) => find.byWidgetPredicate(
    (widget) => widget is Tooltip && widget.message == name,
  );

  testWidgets('a short name is as large as titles are', (tester) async {
    await show(tester, 'Biology');
    expect(title(tester, 'Biology').text.style!.fontSize, 22);
    expect(rest('Biology'), findsNothing);
  });

  testWidgets('a long one is all there, smaller, on two lines', (tester) async {
    const name = 'Study guide: Introduction to Philosophy, first half';
    for (final words in [1.0, 2.0]) {
      await show(tester, name, words: words);
      final paragraph = title(tester, name);
      expect(paragraph.text.style!.fontSize, 14);
      expect(paragraph.didExceedMaxLines, isFalse, reason: '$words');
      // In the bar, which is as high as ever.
      expect(tester.getSize(find.byType(AppBar)).height, 56);
      expect(tester.getRect(find.text(name)).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(find.text(name)).bottom, lessThanOrEqualTo(56));
      expect(rest(name), findsNothing);
    }
  });

  testWidgets('holding one that is longer still shows the rest', (
    tester,
  ) async {
    final name = List.filled(12, 'Philosophy').join(' ');
    await show(tester, name);
    expect(title(tester, name).didExceedMaxLines, isTrue);
    expect(rest(name), findsOneWidget);
  });
}
