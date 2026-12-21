import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/widgets/text_editor_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// Opens the text box over a page, and returns a function that gives
  /// back what it returned once it closes.
  Future<String? Function()> open(
    WidgetTester tester, {
    String text = '',
  }) async {
    String? typed;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async =>
                    typed = await showTextEditor(context, text: text),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return () => typed;
  }

  Future<void> tapOutside(WidgetTester tester) async {
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
  }

  testWidgets('keeps what was typed after a tap outside', (tester) async {
    final typed = await open(tester);
    await tester.enterText(find.byType(TextField), 'Mitochondria');

    await tapOutside(tester);

    expect(find.text('Add text'), findsNothing);
    expect(typed(), 'Mitochondria');
  });

  testWidgets('keeps what was typed after going back', (tester) async {
    final typed = await open(tester, text: 'Cell');
    await tester.enterText(find.byType(TextField), 'Cell wall');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Edit text'), findsNothing);
    expect(typed(), 'Cell wall');
  });

  testWidgets('closes with nothing when nothing changed', (tester) async {
    final typed = await open(tester, text: 'Cell');

    await tapOutside(tester);

    expect(find.text('Edit text'), findsNothing);
    expect(typed(), isNull);
  });

  testWidgets('Cancel throws away what was typed', (tester) async {
    final typed = await open(tester);
    await tester.enterText(find.byType(TextField), 'Mitochondria');

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Add text'), findsNothing);
    expect(typed(), isNull);
  });

  testWidgets('Add gives back what was typed', (tester) async {
    final typed = await open(tester);
    await tester.enterText(find.byType(TextField), 'Mitochondria');

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(typed(), 'Mitochondria');
  });
}
