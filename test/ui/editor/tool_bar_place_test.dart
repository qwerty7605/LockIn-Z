import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/ui/editor/widgets/floating_tool_bar.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

const _phone = Size(375, 800);
const _tablet = Size(1280, 800);

/// Picks [place] where the toolbar is arranged, then closes that.
Future<void> _pick(WidgetTester tester, String place) async {
  await openToolBarSheet(tester, arrange: true);
  await tester.tap(find.widgetWithText(ChoiceChip, place));
  await tester.pumpAndSettle();
  await closeToolBarSheet(tester);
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
      expect(
        _pen(tester).top,
        greaterThanOrEqualTo(tester.getRect(find.byTooltip('Undo')).bottom),
      );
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
      final saved = (await SettingsRepository(db).toolBars()).first;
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
    await SettingsRepository(db).setToolBars(
      const ToolBars(
        first: ToolBarPreferences(place: ToolBarPlace.floating, x: 0, y: 0),
      ),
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

  testWidgetsWithDatabase("a tool's options have as much room to both edges "
      'of a phone, and cover no tool', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone);
    Rect options() => tester.getRect(find.byType(ToolOptionsPanel));
    // What shows of them, when they're too long to fit.
    Rect card() => tester.getRect(
      find
          .ancestor(
            of: find.byType(ToolOptionsPanel),
            matching: find.byType(Material),
          )
          .first,
    );
    for (final place in const ['Bottom', 'Top', 'Left', 'Right']) {
      await _pick(tester, place);
      for (final tool in const ['Pen', 'Shapes']) {
        final why = '$tool, $place';
        await tester.tap(find.byTooltip(tool));
        await tester.pumpAndSettle();
        if (find.byType(ToolOptionsPanel).evaluate().isEmpty) {
          await tester.tap(find.byTooltip(tool));
          await tester.pumpAndSettle();
        }
        final bar = _bar(tester);
        expect(options().left, card().left, reason: why);
        expect(options().right, card().right, reason: why);
        expect(card().overlaps(bar), isFalse, reason: why);
        final (before, after) = switch (place) {
          'Left' => (card().left - bar.right, _phone.width - card().right),
          'Right' => (card().left, bar.left - card().right),
          _ => (card().left, _phone.width - card().right),
        };
        expect(before, closeTo(8, 0.01), reason: why);
        expect(after, closeTo(8, 0.01), reason: why);
        expect(card().top, greaterThanOrEqualTo(8), reason: why);
        expect(card().bottom, lessThanOrEqualTo(_phone.height - 8));
        await tester.tap(find.byTooltip(tool));
        await tester.pumpAndSettle();
        expect(find.byType(ToolOptionsPanel), findsNothing);
      }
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

  for (final (name, size) in const [('phones', _phone), ('tablets', _tablet)]) {
    testWidgetsWithDatabase('the toolbar has the buttons picked on $name', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: size);
      await openToolBarSheet(tester);
      await tapInToolBarSheet(
        tester,
        // Not the button below the last page.
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Add page'),
        ),
      );
      await tester.tap(find.text('Arrange'));
      await tester.pumpAndSettle();
      await tapInToolBarSheet(tester, find.byTooltip('Take Pencil off'));
      await closeToolBarSheet(tester);

      expect(find.byTooltip('Pencil'), findsNothing);
      // At the end.
      final addPage = tester.getRect(find.byTooltip('Add page'));
      expect(
        addPage.left,
        greaterThan(tester.getRect(find.byTooltip('Text')).left),
      );
      await tester.tap(find.byTooltip('Add page'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      expect(await PageRepository(db).getPages(notebook.id), hasLength(2));
      // Kept for next time.
      final saved = (await SettingsRepository(db).toolBars()).first;
      expect(saved.hiddenTools, [EditorTool.pencil, EditorTool.laser]);
      expect(
        saved.buttons.last,
        const ToolBarButton.shortcut(ToolBarShortcut.addPage),
      );
    });
  }

  testWidgetsWithDatabase("picking a tool leaves the toolbar's buttons where "
      'they are', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(800, 1280));
    final tools = EditorTool.values.where((tool) => tool.startsOnBar);
    Map<String, Rect> places() => {
      for (final label in [
        'Scroll with finger',
        ...tools.map((tool) => tool.label),
        'Add tools',
      ])
        label: tester.getRect(find.byTooltip(label)),
    };
    final before = places();
    // All fit, though their colors and sizes are there as well.
    expect(before['Scroll with finger']!.left, greaterThanOrEqualTo(0));
    expect(before['Add tools']!.right, lessThanOrEqualTo(800));
    for (final tool in [...tools.skip(1), EditorTool.pen]) {
      await tester.tap(find.byTooltip(tool.label));
      await tester.pumpAndSettle();
      expect(places(), before, reason: tool.label);
    }
  });

  testWidgetsWithDatabase('buttons move by their handles, and the usual ones '
      'come back', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    await openToolBarSheet(tester, arrange: true);
    final handle = find.descendant(
      of: find.widgetWithText(ListTile, 'Eraser'),
      matching: find.byIcon(LucideIcons.gripVertical),
    );
    await showInToolBarSheet(tester, handle);
    final row = tester.getRect(find.widgetWithText(ListTile, 'Eraser')).height;

    // Up above the pen, the first.
    final drag = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(Offset(0, -row * 4.6 / 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await tester.pumpAndSettle();

    double left(String tool) => tester.getRect(find.byTooltip(tool)).left;
    expect(left('Eraser'), lessThan(left('Pen')));

    await tester.tap(find.text('Add tools'));
    await tester.pumpAndSettle();
    await tapInToolBarSheet(tester, find.text('Standard'));
    await tester.tap(find.text('Replace'));
    await tester.pumpAndSettle();
    expect(left('Eraser'), greaterThan(left('Pen')));
  });
}
