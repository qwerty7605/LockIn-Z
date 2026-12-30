import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/widgets/floating_tool_bar.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/ruler.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

const _phone = Size(360, 780);
const _tablet = Size(1280, 800);

const _ruler = ToolBarButton.shortcut(ToolBarShortcut.ruler);
const _pencil = ToolBarButton.tool(EditorTool.pencil);

final _add = find.byTooltip('Add tools');
final _addToSecond = find.byTooltip('Add tools to the second toolbar');

/// The bar [which], whichever kind it is on this screen.
Finder _bar(WhichToolBar which) => find.byWidgetPredicate(
  (widget) => switch (widget) {
    WideToolBar(which: final its) ||
    CompactToolBar(which: final its) => its == which,
    _ => false,
  },
);

Rect _rect(WidgetTester tester, WhichToolBar which) =>
    tester.getRect(_bar(which));

/// The tool [label] on the bar [which].
Finder _on(WhichToolBar which, String label) =>
    find.descendant(of: _bar(which), matching: find.byTooltip(label));

Future<void> _switchSecond(WidgetTester tester) => tapInToolBarSheet(
  tester,
  find.widgetWithText(SwitchListTile, 'Second toolbar'),
);

/// A notebook with the tool bars [bars].
Future<AppDatabase> _open(
  WidgetTester tester,
  AppDatabase db,
  ToolBars bars, {
  Size size = _phone,
}) async {
  final notebook = await NotebookRepository(db).createNotebook('Biology');
  await SettingsRepository(db).setToolBars(bars);
  await pumpEditor(tester, db, notebook.id, size: size);
  return db;
}

Future<ToolBars> _saved(WidgetTester tester, AppDatabase db) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  return SettingsRepository(db).toolBars();
}

void main() {
  testWidgetsWithDatabase('a second toolbar is filled from its own +, and what '
      'was on the first moves there', (tester, db) async {
    await _open(tester, db, const ToolBars());
    expect(_bar(WhichToolBar.second), findsNothing);
    final pages = tester.getRect(find.byType(PageScroller));

    await openToolBarSheet(tester, arrange: true);
    expect(find.text('Toolbar'), findsOne);
    await _switchSecond(tester);
    expect(find.text('First toolbar'), findsOne);
    await closeToolBarSheet(tester);

    // Across from the first, with nothing on it but how to fill it.
    expect(
      _rect(tester, WhichToolBar.second).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(PageScroller)).top),
    );
    expect(
      _rect(tester, WhichToolBar.first).top,
      greaterThanOrEqualTo(tester.getRect(find.byType(PageScroller)).bottom),
    );
    expect(tester.getRect(find.byType(PageScroller)).height, pages.height - 56);
    expect(find.byType(HandButton), findsOne);

    await tester.tap(find.widgetWithText(TextButton, 'Add tools'));
    await tester.pumpAndSettle();
    expect(find.text('Second toolbar'), findsOne);
    await tapInToolBarSheet(tester, find.text('Ruler'));
    await tapInToolBarSheet(tester, find.text('Pencil'));
    await closeToolBarSheet(tester);

    expect(_on(WhichToolBar.second, 'Ruler'), findsOne);
    expect(_on(WhichToolBar.second, 'Pencil'), findsOne);
    expect(_on(WhichToolBar.first, 'Pencil'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Add tools'), findsNothing);
    final saved = await _saved(tester, db);
    expect(saved.second.buttons, [_ruler, _pencil]);
    expect(saved.first.buttons, isNot(contains(_pencil)));

    // They work from there.
    await tester.tap(find.byTooltip('Ruler'));
    await tester.pumpAndSettle();
    expect(find.byType(RulerOverPages), findsOne);
    await openToolOptions(tester, 'Pencil');
    expect(find.byType(ToolOptionsPanel), findsOne);
  });

  testWidgetsWithDatabase('switched off, its tools are on the first toolbar, '
      'and switched on again they go back', (tester, db) async {
    final bars = const ToolBars().withSecond(true).withButtons(
      WhichToolBar.second,
      const [_ruler, _pencil],
    )!;
    await _open(tester, db, bars);
    await tester.tap(_addToSecond);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arrange'));
    await tester.pumpAndSettle();
    await _switchSecond(tester);

    // What this was about is gone, and so is this.
    expect(find.text('Arrange'), findsNothing);
    expect(_bar(WhichToolBar.second), findsNothing);
    expect(_on(WhichToolBar.first, 'Ruler'), findsOne);
    expect(_on(WhichToolBar.first, 'Pencil'), findsOne);
    final off = await _saved(tester, db);
    expect(off.hasSecond, isFalse);
    expect(off.first.buttons.reversed.take(2), [_pencil, _ruler]);

    await openToolBarSheet(tester, arrange: true);
    await _switchSecond(tester);
    await closeToolBarSheet(tester);
    expect(_on(WhichToolBar.second, 'Ruler'), findsOne);
    expect(_on(WhichToolBar.second, 'Pencil'), findsOne);
    expect(_on(WhichToolBar.first, 'Ruler'), findsNothing);
  });

  testWidgetsWithDatabase('each tool says which toolbar it is on, and the '
      "first one's last tool stays there", (tester, db) async {
    await _open(
      tester,
      db,
      const ToolBars(
        first: ToolBarPreferences(
          buttons: [ToolBarButton.tool(EditorTool.pen), _ruler],
        ),
        second: ToolBarPreferences(buttons: [_pencil], quickPicks: false),
        hasSecond: true,
      ),
    );
    await tester.tap(_addToSecond);
    await tester.pumpAndSettle();
    SemanticsNode tile(String label) => tester.getSemantics(
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && (widget.properties.button ?? false),
        ),
      ),
    );
    const other = 'On the other toolbar';
    expect(tile('Pencil'), isSemantics(isSelected: true, hint: ''));
    expect(tile('Pen'), isSemantics(isSelected: false, hint: other));
    expect(tile('Eraser'), isSemantics(isSelected: false, hint: ''));
    expect(find.text('1'), findsOne);
    expect(find.text('2'), findsOne);
    await showInToolBarSheet(tester, find.text('Ruler'));
    expect(tile('Ruler'), isSemantics(isSelected: false, hint: other));

    await tapInToolBarSheet(tester, find.text('Ruler'));
    expect(tile('Ruler'), isSemantics(isSelected: true, hint: ''));
    await tapInToolBarSheet(tester, find.text('Pen'));
    expect(tile('Pen'), isSemantics(isSelected: false, hint: other));
    await tapInToolBarSheet(tester, find.text('Pencil'));
    await tapInToolBarSheet(tester, find.text('Ruler'));
    await closeToolBarSheet(tester);
    expect(find.widgetWithText(TextButton, 'Add tools'), findsOne);
    expect((await _saved(tester, db)).second.buttons, isEmpty);
  });

  for (final (name, size) in const [
    ('phones', _phone),
    ('phones held sideways', Size(780, 360)),
    ('tablets', _tablet),
  ]) {
    testWidgetsWithDatabase('both are there and apart wherever they are, on '
        '$name', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final settings = SettingsRepository(db);
      for (final one in ToolBarPlace.values) {
        for (final two in ToolBarPlace.values) {
          for (final buttons in const [
            <ToolBarButton>[],
            [_ruler, _pencil],
          ]) {
            final why = '$one, $two, $buttons';
            await settings.setToolBars(
              ToolBars(
                first: ToolBarPreferences(place: one),
                second: ToolBars.empty.copyWith(place: two, buttons: buttons),
                hasSecond: true,
              ),
            );
            await tester.pumpWidget(const SizedBox.shrink());
            await pumpEditor(tester, db, notebook.id, size: size);
            expect(tester.takeException(), isNull, reason: why);
            final first = _rect(tester, WhichToolBar.first);
            final second = _rect(tester, WhichToolBar.second);
            expect(first.overlaps(second), isFalse, reason: why);
            expect((Offset.zero & size).contains(second.center), isTrue);
            expect(_add.hitTestable(), findsOne, reason: why);
            expect(
              find
                  .descendant(
                    of: _bar(WhichToolBar.second),
                    matching: find.byIcon(LucideIcons.plus),
                  )
                  .hitTestable(),
              findsOne,
              reason: why,
            );
            expect(
              find.byType(FloatingToolBar),
              findsNWidgets(
                [
                  one,
                  two,
                ].where((place) => place == ToolBarPlace.floating).length,
              ),
            );
            // Only what floats is over the pages.
            final pages = tester.getRect(find.byType(PageScroller));
            for (final (place, bar) in [(one, first), (two, second)]) {
              expect(
                pages.overlaps(bar),
                place == ToolBarPlace.floating,
                reason: why,
              );
            }
          }
        }
      }
    });
  }

  testWidgetsWithDatabase(
    'each floating one is dragged and turned on its own',
    (tester, db) async {
      await _open(
        tester,
        db,
        ToolBars(
          first: const ToolBarPreferences(place: ToolBarPlace.floating),
          second: ToolBars.empty.copyWith(
            place: ToolBarPlace.floating,
            buttons: [_ruler, _pencil],
          ),
          hasSecond: true,
        ),
        size: _tablet,
      );
      final first = _rect(tester, WhichToolBar.first);
      final before = _rect(tester, WhichToolBar.second);
      final handle = find.byTooltip('Move the second toolbar');
      await tester.timedDrag(
        handle,
        const Offset(200, 80),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      final after = _rect(tester, WhichToolBar.second);
      expect(after.left, closeTo(before.left + 200, 25));
      expect(after.top, closeTo(before.top + 80, 25));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      final turned = _rect(tester, WhichToolBar.second);
      expect(turned.width, greaterThan(turned.height));
      expect(_rect(tester, WhichToolBar.first), first);
      final saved = await _saved(tester, db);
      expect(saved.second.vertical, isFalse);
      expect(saved.first.vertical, isTrue);
    },
  );

  testWidgetsWithDatabase('the laser has one button while it points, on the '
      'toolbar it is on or else the first', (tester, db) async {
    const laser = ToolBarButton.tool(EditorTool.laser);
    await _open(
      tester,
      db,
      ToolBars(
        second: ToolBars.empty.copyWith(buttons: [laser]),
        hasSecond: true,
      ),
    );
    await tester.tap(find.byTooltip('Laser pointer'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Laser pointer'), findsOne);
    expect(_on(WhichToolBar.second, 'Laser pointer'), findsOne);
  });
}
