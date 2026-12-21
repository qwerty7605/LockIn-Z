import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/ui/editor/widgets/floating_tool_bar.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

const _phone = Size(375, 800);
const _tablet = Size(1280, 800);

Future<void> _pick(WidgetTester tester, String place) async {
  await tester.tap(find.byTooltip('More options'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Toolbar position'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(place));
  await tester.pumpAndSettle();
}

Rect _pen(WidgetTester tester) => tester.getRect(find.byTooltip('Pen'));
Rect _pages(WidgetTester tester) => tester.getRect(find.byType(PageScroller));
Rect _bar(WidgetTester tester) => tester.getRect(find.byType(CompactToolBar));

void main() {
  for (final (name, size) in const [('phones', _phone), ('tablets', _tablet)]) {
    testWidgetsWithDatabase('the tools move to each side on $name', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: size);

      await _pick(tester, 'Left');
      expect(_pen(tester).right, lessThanOrEqualTo(_pages(tester).left));

      await _pick(tester, 'Right');
      expect(_pen(tester).left, greaterThanOrEqualTo(_pages(tester).right));
      expect(_pages(tester).left, 0);

      await _pick(tester, 'Top');
      expect(_pen(tester).bottom, lessThanOrEqualTo(_pages(tester).top));
      expect(_pages(tester).width, size.width);

      await _pick(tester, 'Bottom');
      expect(_pen(tester).top, greaterThanOrEqualTo(_pages(tester).bottom));

      // Every tool is still there.
      expect(find.byTooltip('Scroll with finger').hitTestable(), findsOne);
      expect(find.byTooltip('Lasso').hitTestable(), findsOne);
    });

    testWidgetsWithDatabase('the floating tools can be dragged on $name', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: size);
      await _pick(tester, 'Floating');
      final pages = _pages(tester);
      expect(pages.width, size.width);
      final before = _bar(tester);

      final handle = find.byTooltip('Move toolbar');
      await tester.timedDrag(
        handle,
        const Offset(-120, -60),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();

      expect(_bar(tester).left, closeTo(before.left - 120, 25));
      expect(_bar(tester).top, closeTo(before.top - 60, 25));
      // Nothing was drawn under the handle.
      expect(await db.select(db.strokes).get(), isEmpty);

      // It stays on the pages however far it's dragged.
      await tester.timedDrag(
        handle,
        const Offset(-3000, 3000),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(_bar(tester).left, greaterThanOrEqualTo(pages.left));
      expect(_bar(tester).bottom, lessThanOrEqualTo(pages.bottom));
      final saved = await SettingsRepository(db).toolBarPreferences();
      expect((saved.x, saved.y), (0, 1));
    });
  }

  testWidgetsWithDatabase('tapping the handle turns the floating tools', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone);
    await _pick(tester, 'Floating');
    expect(_bar(tester).height, greaterThan(_bar(tester).width));

    await tester.tap(find.byTooltip('Move toolbar'));
    await tester.pumpAndSettle();

    expect(_bar(tester).width, greaterThan(_bar(tester).height));
    expect(_bar(tester).right, lessThanOrEqualTo(_phone.width));
    expect(find.byTooltip('Text').hitTestable(), findsOne);
  });

  testWidgetsWithDatabase('the next notebook has the tools there too', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await SettingsRepository(db).setToolBarPreferences(
      const ToolBarPreferences(place: ToolBarPlace.floating, x: 0, y: 0),
    );

    await pumpEditor(tester, db, notebook.id, size: _phone);

    expect(find.byType(FloatingToolBar), findsOne);
    expect(_bar(tester).left, lessThan(20));
  });

  testWidgetsWithDatabase("tools along a side open their options toward "
      'the pages', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    for (final side in const ['Left', 'Right']) {
      await _pick(tester, side);
      expect(find.byType(Slider), findsNothing);

      await tester.tap(find.byTooltip('Pen'));
      await tester.pumpAndSettle();

      expect(find.byType(ToolSizeSlider), findsOne);
      final options = tester.getRect(find.byType(ToolOptionsPanel));
      final bar = _bar(tester);
      if (side == 'Left') {
        expect(options.left, greaterThanOrEqualTo(bar.right));
      } else {
        expect(options.right, lessThanOrEqualTo(bar.left));
      }
      await tester.tap(find.byTooltip('Pen'));
      await tester.pumpAndSettle();
    }
  });

  testWidgetsWithDatabase('tools along a side scroll on a phone on its side', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(800, 320));
    await _pick(tester, 'Left');

    await tester.drag(find.byTooltip('Pen'), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Text').hitTestable(), findsOne);
  });
}
