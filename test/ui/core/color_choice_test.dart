import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/color_choice.dart';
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
}
