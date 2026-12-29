import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/ui/core/menu_in_parts.dart';
import 'package:lockin_z/ui/editor/widgets/editor_menu.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

void main() {
  final menu = find.byType(MenuInParts<EditorMenuItem>);
  final lines = find.descendant(
    of: menu,
    matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
  );

  testWidgetsWithDatabase('has little enough in it for a phone, and all of the '
      'rest in its parts', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(360, 780));
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();

    // In view without scrolling.
    expect(lines.evaluate().length, lessThanOrEqualTo(14));
    expect(lines.hitTestable(), findsNWidgets(lines.evaluate().length));
    final width = tester.getSize(menu).width;
    double middleOf(IconData icon) =>
        tester.getCenter(find.byIcon(icon).first).dx;
    final arrows = middleOf(LucideIcons.chevronRight);

    for (final part in EditorMenuPart.values) {
      await tester.tap(find.text(part.label));
      await tester.pumpAndSettle();
      expect(tester.getSize(menu).width, width);
      // What's on is ticked where the arrows were.
      if (part == EditorMenuPart.writing) {
        expect(middleOf(LucideIcons.check), arrows);
      }
      for (final item in EditorMenuItem.values) {
        // These need a planner or a wide screen.
        if (item
            case EditorMenuItem.dayPages ||
                EditorMenuItem.ownTabs ||
                EditorMenuItem.twoPages) {
          continue;
        }
        if (item.part == part) {
          expect(find.text(item.label), findsOneWidget, reason: item.label);
        }
      }
      expect(find.text('Study guide'), findsNothing);
      // Its name leads back.
      await tester.tap(find.text(part.label));
      await tester.pumpAndSettle();
      expect(find.text('Study guide'), findsOneWidget);
    }
  });

  testWidgetsWithDatabase('does what is picked in a part, and starts at its '
      'top the next time', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(360, 780));
    await pickInMenu(tester, 'Add page');
    expect(menu, findsNothing);
    expect(find.byType(PageCanvas), findsWidgets);
    expect(await db.select(db.pages).get(), hasLength(2));

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Study guide'), findsOneWidget);
    expect(find.text('Add page'), findsNothing);
  });

  testWidgetsWithDatabase('a part opens at its first line on a low screen', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(800, 360));
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Writing and drawing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Writing and drawing'));
    await tester.pumpAndSettle();
    expect(find.text('Writing and drawing').hitTestable(), findsOneWidget);
    expect(find.text('Draw with finger').hitTestable(), findsOneWidget);
  });
}
