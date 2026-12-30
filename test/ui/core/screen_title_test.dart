import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/screen_title.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a title too long for its room shrinks instead of being cut', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<double> widthOf(String title) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              title: ScreenTitle(title),
              actions: [
                for (var i = 0; i < 3; i++)
                  IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
              ],
            ),
          ),
        ),
      );
      final words = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(ScreenTitle),
          matching: find.byType(RichText),
        ),
      );
      expect(words.didExceedMaxLines, isFalse);
      return tester.getRect(find.text(title)).width;
    }

    // The tests' letters are as wide as they're tall: 22 here.
    expect(await widthOf('Six'), 3 * 22);
    expect(await widthOf('Study with friends'), lessThan(320 - 3 * 48));
  });
}
