import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/form_buttons.dart';
import 'package:lockin_z/ui/core/form_sheet.dart';
import 'package:lockin_z/ui/core/sheet.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// Opens a form with [fields] fields on a screen of [size], under which a
  /// keyboard takes [keyboard].
  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 780),
    double keyboard = 0,
    int fields = 12,
    double words = 1,
    String saveLabel = 'Save',
    bool canDelete = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(words)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSheet<void>(
                context,
                builder: (context) => FormSheet(
                  fields: [
                    const Text('The form'),
                    for (var i = 1; i <= fields; i++)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: TextField(
                          key: ValueKey(i),
                          minLines: 1,
                          maxLines: 3,
                        ),
                      ),
                  ],
                  buttons: FormButtons(
                    saveLabel: saveLabel,
                    onSave: () => Navigator.pop(context),
                    onDelete: canDelete ? () {} : null,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Finder field(int i) => find.byKey(ValueKey(i));
  final save = find.widgetWithText(FilledButton, 'Save');
  bool showsLine(WidgetTester tester) =>
      tester.widget<Divider>(find.byType(Divider)).color != Colors.transparent;

  testWidgets('the buttons of a long form are in sight above the keyboard', (
    tester,
  ) async {
    await open(tester, keyboard: 300);
    final before = tester.getRect(save);
    expect(before.bottom, lessThan(780 - 300));
    expect(save.hitTestable(), findsOneWidget);

    // Whatever is typed in is above them, and they stay where they are.
    await tester.showKeyboard(field(12));
    await tester.pumpAndSettle();
    expect(tester.getRect(field(12)).bottom, lessThan(before.top));
    expect(tester.getRect(save), before);

    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('The form'), findsNothing);
  });

  testWidgets('a line says that there is more under them, until the end', (
    tester,
  ) async {
    await open(tester);
    expect(showsLine(tester), isTrue);
    // What scrolls inside a field doesn't count.
    await tester.enterText(field(2), 'a\nb\nc\nd\ne\nf');
    await tester.pumpAndSettle();
    expect(showsLine(tester), isTrue);

    await tester.scrollUntilVisible(
      field(12),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(FormSheet), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(showsLine(tester), isFalse);
  });

  testWidgets('a short form is only as high as it needs to be', (tester) async {
    await open(tester, fields: 1);
    expect(tester.getSize(find.byType(FormSheet)).height, lessThan(200));
    expect(showsLine(tester), isFalse);
  });

  testWidgets('with hardly any room they come after the fields', (
    tester,
  ) async {
    await open(tester, size: const Size(780, 360), keyboard: 200);
    await tester.showKeyboard(field(1));
    await tester.pumpAndSettle();
    // The field being typed in has the room.
    expect(field(1).hitTestable(), findsOneWidget);
    expect(save.hitTestable(), findsNothing);

    await tester.enterText(field(1), 'Biology');
    await tester.pumpAndSettle();
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);

    // Without the keyboard there's room, and what was typed is still there.
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    expect(find.text('Biology'), findsOneWidget);
  });

  testWidgets('with big words the buttons go under each other', (tester) async {
    await open(
      tester,
      size: const Size(320, 640),
      words: 2,
      saveLabel: 'Create, 69 pages',
      canDelete: true,
    );
    expect(tester.takeException(), isNull);
    final create = tester.getRect(find.text('Create, 69 pages'));
    final cancel = tester.getRect(find.text('Cancel'));
    expect(create.bottom, lessThanOrEqualTo(cancel.top));
    for (final words in ['Create, 69 pages', 'Cancel', 'Delete']) {
      final at = tester.getRect(find.text(words));
      expect(at.left, greaterThanOrEqualTo(0));
      expect(at.right, lessThanOrEqualTo(320));
      expect(at.bottom, lessThanOrEqualTo(640));
    }
  });
}
