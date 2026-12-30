import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/ui/core/menu_in_parts.dart';
import 'package:lockin_z/ui/editor/widgets/editor_menu.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/voice.dart';

void main() {
  final menu = find.byType(MenuInParts<EditorMenuItem>);
  final lines = find.descendant(
    of: menu,
    matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
  );

  /// These need a planner or a wide screen.
  bool isRare(EditorMenuItem item) => switch (item) {
    EditorMenuItem.dayPages ||
    EditorMenuItem.ownTabs ||
    EditorMenuItem.twoPages => true,
    _ => false,
  };

  testWidgetsWithDatabase('has little in it, and all of the rest in its '
      'parts', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(
      tester,
      db,
      notebook.id,
      size: const Size(360, 780),
      voice: FakeVoice(),
    );
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();

    // In view without scrolling.
    expect(lines.evaluate().length, lessThanOrEqualTo(8));
    expect(lines.hitTestable(), findsNWidgets(lines.evaluate().length));
    final width = tester.getSize(menu).width;

    for (final part in EditorMenuPart.values) {
      if (part == EditorMenuPart.pages) continue;
      await tester.tap(find.text(part.label));
      await tester.pumpAndSettle();
      expect(tester.getSize(menu).width, width);
      for (final item in EditorMenuItem.values) {
        if (item.part == part) {
          expect(find.text(item.label), findsOneWidget, reason: item.label);
        }
      }
      expect(find.text('Version history'), findsNothing);
      // Its name leads back.
      await tester.tap(find.text(part.label));
      await tester.pumpAndSettle();
      expect(find.text('Version history'), findsOneWidget);
    }
  });

  testWidgetsWithDatabase('starts at its top the next time', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(360, 780));
    await pickInMenu(tester, 'Calculator');
    expect(menu, findsNothing);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Version history'), findsOneWidget);
    expect(find.text('Calculator'), findsNothing);
  });

  testWidgetsWithDatabase('a part opens at its first line on a low screen', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(800, 260));
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add to page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to page'));
    await tester.pumpAndSettle();
    expect(find.text('Add to page').hitTestable(), findsOneWidget);
    expect(find.text('Take a photo').hitTestable(), findsOneWidget);
  });

  group('the page number', () {
    final number = find.byTooltip('Pages');

    testWidgetsWithDatabase('opens everything about pages', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: const Size(360, 780));
      expect(
        tester.getSemantics(number),
        isSemantics(
          label: 'Page 1 of 1',
          tooltip: 'Pages',
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(tester.getSize(number).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(number).width, greaterThanOrEqualTo(48));
      expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);

      await tester.tap(number);
      await tester.pumpAndSettle();
      for (final item in EditorMenuItem.values) {
        if (isRare(item)) continue;
        expect(
          find.text(item.label).hitTestable(),
          item.part == EditorMenuPart.pages ? findsOneWidget : findsNothing,
          reason: item.label,
        );
      }
      // There is no other one to go to, and the last one can't go.
      PopupMenuItem<EditorMenuItem> line(String label) => tester.widget(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
        ),
      );
      expect(line('Go to page').enabled, isFalse);
      expect(line('Delete page').enabled, isFalse);
      expect(line('Paper').enabled, isTrue);

      // Not the button below the last page.
      await tester.tap(find.text('Add page').last);
      await tester.pumpAndSettle();
      expect(find.byType(PageCanvas), findsWidgets);
      expect(await db.select(db.pages).get(), hasLength(2));
      expect(find.text('2 / 2'), findsOneWidget);
    });

    testWidgetsWithDatabase('goes to the page typed', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: const Size(360, 780));
      for (var page = 1; page < 12; page++) {
        await pickInMenu(tester, 'Add page');
      }
      expect(find.text('12 / 12'), findsOneWidget);

      await pickInMenu(tester, 'Go to page');
      expect(find.text('1 to 12'), findsOneWidget);
      final field = find.byType(TextField);
      bool canGo() =>
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, 'Go'))
              .onPressed !=
          null;
      expect(canGo(), isFalse);
      // Pages there aren't, and what isn't a number.
      for (final (typed, shown) in const [
        ('0', '0'),
        ('00', '00'),
        ('13', '13'),
        ('-4', '4'),
        ('9999999999999999999999', '99'),
        ('x', ''),
        ('', ''),
      ]) {
        await tester.enterText(field, typed);
        await tester.pump();
        expect(tester.widget<TextField>(field).controller!.text, shown);
        expect(canGo(), shown == '4', reason: typed);
        if (shown == '4') continue;
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();
        expect(field, findsOneWidget, reason: typed);
      }

      await tester.enterText(field, '3');
      await tester.pump();
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(find.text('3 / 12'), findsOneWidget);

      // With the keyboard's own button too.
      await pickInMenu(tester, 'Go to page');
      await tester.enterText(field, '11');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();
      expect(find.text('11 / 12'), findsOneWidget);
    });

    testWidgetsWithDatabase('hides no corner of the first page for good', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: const Size(360, 780));
      // One page alone is in the middle, below the number.
      await pickInMenu(tester, 'Add page');
      await pickInMenu(tester, 'Go to page');
      await tester.enterText(find.byType(TextField), '1');
      await tester.pump();
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      final page = find.byType(PageCanvas).first;
      expect(
        tester.getRect(number).bottom,
        greaterThan(tester.getRect(page).top),
      );

      await tester.tap(find.byTooltip('Scroll with finger'));
      await tester.pumpAndSettle();
      await tester.drag(page, const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(page).top,
        greaterThanOrEqualTo(tester.getRect(number).bottom),
      );
    });
  });
}
