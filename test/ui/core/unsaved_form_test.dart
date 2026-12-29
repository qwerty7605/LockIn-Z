import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/form_buttons.dart';
import 'package:lockin_z/ui/core/sheet.dart';
import 'package:lockin_z/ui/core/unsaved_form.dart';
import 'package:material_ui/material_ui.dart';

/// A form with one field, whose result is what's typed in it.
class _Form extends StatefulWidget {
  const _Form();

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _name = TextEditingController(text: 'Math');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UnsavedForm<String>(
    isChanged: () => _name.text != 'Math',
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('The form'),
          TextField(controller: _name),
          FormButtons(onSave: () => Navigator.pop(context, _name.text)),
        ],
      ),
    ),
  );
}

void main() {
  late List<String?> results;
  late bool closed;

  Future<void> open(WidgetTester tester, {bool typed = false}) async {
    results = [];
    closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final result = await showSheet<String>(
                context,
                builder: (context) => const _Form(),
              );
              closed = true;
              results.add(result);
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    if (typed) {
      await tester.enterText(find.byType(TextField), 'Biology');
      await tester.pumpAndSettle();
    }
  }

  /// The ways to close a sheet without saving.
  final ways = <String, Future<void> Function(WidgetTester)>{
    'going back': (tester) async {
      await tester.binding.handlePopRoute();
    },
    'a tap beside it': (tester) => tester.tapAt(const Offset(20, 20)),
    'pulling it down': (tester) =>
        tester.fling(find.text('The form'), const Offset(0, 400), 2000),
    'Cancel': (tester) => tester.tap(find.text('Cancel')),
  };

  for (final MapEntry(key: way, value: close) in ways.entries) {
    testWidgets('$way closes a form nothing was changed in', (tester) async {
      await open(tester);
      await close(tester);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('The form'), findsNothing);
      expect(closed, isTrue);
      expect(results, [null]);
    });

    testWidgets("$way asks about what isn't saved", (tester) async {
      await open(tester, typed: true);
      final before = tester.getTopLeft(find.text('The form'));
      await close(tester);
      await tester.pumpAndSettle();
      expect(find.text('Close without saving?'), findsOneWidget);

      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      // It's back where it was, with what was typed.
      expect(tester.getTopLeft(find.text('The form')), before);
      expect(find.text('Biology'), findsOneWidget);
      expect(closed, isFalse);

      await close(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Don't save"));
      await tester.pumpAndSettle();
      expect(find.text('The form'), findsNothing);
      expect(results, [null]);
    });
  }

  testWidgets('going back from the question goes back to the form', (
    tester,
  ) async {
    await open(tester, typed: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Biology'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('Save asks nothing', (tester) async {
    await open(tester, typed: true);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(results, ['Biology']);
  });
}
