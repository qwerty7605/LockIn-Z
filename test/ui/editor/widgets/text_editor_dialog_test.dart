import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/ui/editor/widgets/text_editor_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// Opens the text box over a page, and returns a function that gives
  /// back what it returned once it closes.
  Future<String? Function()> open(
    WidgetTester tester, {
    String text = '',
    TextLook? look,
    ValueChanged<TypedText?>? onTyped,
  }) async {
    TypedText? typed;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  typed = await showTextEditor(context, text: text, look: look);
                  onTyped?.call(typed);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return () => typed?.content;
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

  testWidgets('gives back how the words look', (tester) async {
    TypedText? typed;
    await open(tester, onTyped: (text) => typed = text);
    await tester.enterText(find.byType(TextField), 'Water\nH2O');
    final field = tester.widget<TextField>(find.byType(TextField));

    Future<void> press(String name) async {
      final button = find.byTooltip(name);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    field.controller!.selection = const TextSelection(
      baseOffset: 0,
      extentOffset: 5,
    );
    await press('Bold');
    await press('Title or heading');
    await tester.tap(find.text('Heading'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await press('Highlight the words');
    await tester.tap(find.byTooltip('Yellow'));
    await tester.pumpAndSettle();
    field.controller!.selection = const TextSelection(
      baseOffset: 7,
      extentOffset: 8,
    );
    await press('Lowered, as in H₂O');
    await press('Checkboxes');
    await press('Color of the box');
    await tester.tap(find.byTooltip('Blue'));
    await tester.pumpAndSettle();
    await press('Side of the lines');
    await tester.tap(find.text('Center'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    final (:content, :look) = typed!;
    expect(content, 'Water\nH2O');
    expect(look!.letter(0).has(LetterMark.bold), isTrue);
    expect(look.letter(0).highlight, isNotNull);
    expect(look.letter(7).has(LetterMark.lowered), isTrue);
    expect(look.line(0).size, LineSize.heading);
    expect(look.line(1).marker, LineMarker.checkbox);
    expect(look.side, TextSide.center);
    expect(look.fill, isNotNull);
    expect(look.border, isNull);
  });

  testWidgets('types symbols where the cursor is', (tester) async {
    final typed = await open(tester, text: '2 r');
    tester.widget<TextField>(find.byType(TextField)).controller!.selection =
        const TextSelection.collapsed(offset: 2);
    await tester.ensureVisible(find.byTooltip('Symbols'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Symbols'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('π'));
    await tester.pumpAndSettle();
    await tapOutside(tester);

    expect(typed(), '2 πr');
  });

  testWidgets('a tap beside a line ticks it', (tester) async {
    TypedText? typed;
    await open(
      tester,
      text: 'One\nTwo',
      look: TextLook(
        lines: List.filled(2, const LineLook(marker: LineMarker.checkbox)),
      ),
      onTyped: (text) => typed = text,
    );

    final box = tester.getRect(find.byType(TextField));
    await tester.tapAt(box.topLeft + const Offset(-20, 32));
    await tester.pumpAndSettle();
    await tapOutside(tester);

    expect(typed!.look!.lines.map((line) => line.isDone), [false, true]);
  });
}
