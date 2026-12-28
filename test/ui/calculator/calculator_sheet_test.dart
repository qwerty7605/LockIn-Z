import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/calculator/widgets/calculator_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('works out a sum and puts it on the page', (tester) async {
    String? inserted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showCalculator(context, onInsert: (text) => inserted = text),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> press(List<String> keys) async {
      for (final key in keys) {
        await tester.ensureVisible(find.text(key).last);
        await tester.tap(find.text(key).last);
        await tester.pumpAndSettle();
      }
    }

    await press(['Open', '1', '2', '×', '3']);
    expect(find.text('= 36'), findsOneWidget);
    await press(['+', '√', '1', '6', '=']);
    expect(find.text('40'), findsOneWidget);
    // Goes on with the result, while a digit starts anew.
    await press(['÷', '8', '=']);
    expect(find.text('5'), findsNWidgets(2));
    await press(['7']);
    expect(find.text('7'), findsNWidgets(2));

    await press(['÷', '0', '=']);
    expect(find.text("Can't divide by 0"), findsOneWidget);
    await press(['⌫', '2']);
    expect(find.text('= 3.5'), findsOneWidget);

    await press(['C', 'More', 'sin', '3', '0', '( )', '=']);
    expect(find.text('0.5'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('What you worked out before'));
    await tester.tap(find.byTooltip('What you worked out before'));
    await tester.pumpAndSettle();
    expect(find.text('40÷8 = 5'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Put it on the page'));
    await tester.tap(find.byTooltip('Put it on the page'));
    await tester.pumpAndSettle();
    expect(inserted, 'sin(30) = 0.5');
  });
}
