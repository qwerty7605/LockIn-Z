import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/list_field.dart';
import 'package:lockin_z/ui/core/pick_field.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  final picked = <String?>[];
  setUp(picked.clear);

  Future<void> pump(
    WidgetTester tester, {
    double width = 300,
    String? now,
    List<DropdownMenuItem<String?>>? items,
    bool canPick = true,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TextField(),
                ListField<String?>(
                  label: 'Subject',
                  icon: Icons.book,
                  helper: 'What it is about',
                  picked: now,
                  items:
                      items ??
                      const [
                        DropdownMenuItem(value: null, child: Text('None')),
                        DropdownMenuItem(value: 'math', child: Text('Math')),
                        DropdownMenuItem(value: 'bio', child: Text('Biology')),
                      ],
                  onPicked: canPick ? picked.add : null,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  final field = find.byType(ListField<String?>);
  // Where the choices are, while the list is open.
  Finder list() => find.byType(ListView);

  testWidgets('opens a list as wide as the field, over it', (tester) async {
    await pump(tester);
    final sides = tester.getRect(field);
    await tester.tap(field);
    await tester.pumpAndSettle();

    final open = tester.getRect(list());
    expect(open.left, sides.left);
    expect(open.right, sides.right);
    final choice = tester.getRect(find.text('Biology'));
    expect(choice.left - open.left, 16);

    // With the corners of the fields and of the other menus.
    final corners = tester.widget<ClipRRect>(
      find.ancestor(of: list(), matching: find.byType(ClipRRect)).first,
    );
    expect(
      corners.borderRadius,
      (AppTheme.light.popupMenuTheme.shape! as RoundedRectangleBorder)
          .borderRadius,
    );

    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    expect(picked, ['bio']);
    expect(list(), findsNothing);
  });

  testWidgets('shows what is picked, also when that changes elsewhere', (
    tester,
  ) async {
    await pump(tester, now: 'math');
    expect(find.text('Math').hitTestable(), findsOne);
    expect(find.text('What it is about'), findsOne);
    await pump(tester, now: 'bio');
    expect(find.text('Biology').hitTestable(), findsOne);
    expect(find.text('Math').hitTestable(), findsNothing);
    await pump(tester);
    expect(find.text('None').hitTestable(), findsOne);
  });

  testWidgets('writes what is picked like the other fields', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              PickField(label: 'Date', text: 'Monday', onTap: () {}),
              ListField<int>(
                label: 'Repeats',
                picked: 1,
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Every week')),
                ],
                onPicked: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    TextStyle look(String words) => tester
        .widget<RichText>(
          find.descendant(
            of: find.text(words),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    final date = look('Monday');
    final repeats = look('Every week');
    expect(repeats.fontSize, date.fontSize);
    expect(repeats.fontWeight, date.fontWeight);
    expect(repeats.letterSpacing, date.letterSpacing);
    expect(repeats.color, date.color);
  });

  testWidgets('puts the keyboard away', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Math'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('has room for a long choice in a narrow list', (tester) async {
    const long = 'On the day before that · too late';
    await pump(
      tester,
      width: 170,
      items: const [
        DropdownMenuItem(value: null, child: Text('None')),
        DropdownMenuItem(value: 'late', child: Text(long)),
      ],
    );
    await tester.tap(field);
    await tester.pumpAndSettle();
    final words = tester.renderObject<RenderBox>(find.text(long).last);
    expect(words.size.height, greaterThan(32));
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.text(long).last).right,
      lessThanOrEqualTo(tester.getRect(list()).right - 16),
    );
  });

  testWidgets("doesn't open when nothing can be picked", (tester) async {
    await pump(tester, canPick: false);
    await tester.tap(field, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(list(), findsNothing);
  });
}
