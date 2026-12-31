import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/core/color_choice.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a common color is picked with one tap', (tester) async {
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await showColorChoice(context, initial: 0xFFD32F2F),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Color 2E7D32'));
    await tester.pumpAndSettle();
    expect(picked, 0xFF2E7D32);
  });

  testWidgets('every color has the room a finger needs', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showColorChoice(context, initial: 0xFFD32F2F),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(ColorDot), findsNWidgets(choiceColors.length));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('any color comes from the wheel', (tester) async {
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await showColorChoice(context, initial: 0xFF123456),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    // A color that isn't one of the common ones opens on the wheel.
    expect(find.bySemanticsLabel('Color wheel'), findsOneWidget);
    await tester.tap(find.text('Use it'));
    await tester.pumpAndSettle();
    expect(picked, isNotNull);
    expect(Color(picked!).a, 1);
  });

  testWidgets('the wheel fits a small phone with big letters', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await showColorChoice(context, initial: 0xFF123456),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Use it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use it'));
    await tester.pumpAndSettle();
    expect(picked, isNotNull);
  });

  test('samples as dark or as light as the app have a clear edge', () {
    const black = Color(0xFF1B1B1F);
    const white = Color(0xFFFFFFFF);
    const blue = Color(0xFF1E5BD8);
    final light = AppTheme.light.colorScheme;
    final dark = AppTheme.of(const AppLook(), Brightness.dark).colorScheme;
    for (final (color, scheme) in [(black, dark), (white, light)]) {
      expect(
        contrastOf(sampleEdge(color, scheme), scheme.surface),
        greaterThan(3),
      );
    }
    for (final (color, scheme) in [
      (black, light),
      (white, dark),
      (blue, light),
      (blue, dark),
    ]) {
      expect(sampleEdge(color, scheme), scheme.outlineVariant);
    }
  });
}
