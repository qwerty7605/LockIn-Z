import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/ready_made_tool_bar.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/widgets/ruler.dart';
import 'package:lockin_z/ui/editor/widgets/side_by_side.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/drawing_tools.dart';
import '../../helpers/editor.dart';
import '../../helpers/voice.dart';

const _phone = Size(360, 780);
const _tablet = Size(800, 1280);

final _add = find.byTooltip('Add tools');

/// The ready-made toolbars.
const _sets = ['Standard', 'Math', 'Reading', 'Drawing'];

/// What says [label] in the sheet: the notebook under it has an "Add page"
/// too.
Finder _inSheet(String label) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(label));

/// The tile of the tool [label] in the sheet.
Finder _tile(String label) => find.ancestor(
  of: _inSheet(label),
  matching: find.byWidgetPredicate(
    (widget) => widget is Semantics && (widget.properties.button ?? false),
  ),
);

Future<void> _show(WidgetTester tester, String label) =>
    showInToolBarSheet(tester, _inSheet(label));

Future<void> _tap(WidgetTester tester, String label) =>
    tapInToolBarSheet(tester, _inSheet(label));

Future<List<ToolBarButton>> _saved(WidgetTester tester, AppDatabase db) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  return (await SettingsRepository(db).toolBars()).first.buttons;
}

void main() {
  for (final (name, size) in const [('phones', _phone), ('tablets', _tablet)]) {
    testWidgetsWithDatabase('the button that adds tools is at the end of the '
        'bar wherever it is, also when that is too long, on $name', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final settings = SettingsRepository(db);
      for (final place in ToolBarPlace.values) {
        for (final long in [false, true]) {
          final why = '$place, $long';
          await settings.setToolBars(
            ToolBars(
              first: ToolBarPreferences(
                place: place,
                buttons: [
                  ...ToolBarPreferences.standardButtons,
                  if (long)
                    for (final shortcut in ToolBarShortcut.values)
                      ToolBarButton.shortcut(shortcut),
                ],
              ),
            ),
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await pumpEditor(tester, db, notebook.id, size: size);
          expect(_add.hitTestable(), findsOne, reason: why);
          final stands = switch (place) {
            ToolBarPlace.left ||
            ToolBarPlace.right ||
            ToolBarPlace.floating => true,
            _ => false,
          };
          final add = tester.getRect(_add);
          final hand = tester.getRect(find.byTooltip('Scroll with finger'));
          for (final tool in find.byType(ToolButton).hitTestable().evaluate()) {
            final button = tester.getRect(
              find.byElementPredicate((element) => element == tool),
            );
            expect(
              stands ? button.bottom : button.right,
              lessThanOrEqualTo(stands ? add.top : add.left),
              reason: why,
            );
          }
          // As far from its end of the bar as the hand is from the other.
          if (place == ToolBarPlace.top || place == ToolBarPlace.bottom) {
            expect(size.width - add.right, closeTo(hand.left, 1), reason: why);
          }
        }
      }
    });
  }

  testWidgetsWithDatabase('a tap puts a tool on the toolbar, and another '
      'takes it off', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone);
    const ruler = ToolBarButton.shortcut(ToolBarShortcut.ruler);
    await openToolBarSheet(tester);
    expect(tester.getSemantics(_tile('Pen')), isSemantics(isSelected: true));
    await _show(tester, 'Ruler');
    expect(tester.getSemantics(_tile('Ruler')), isSemantics(isSelected: false));
    final before = tester.getRect(_tile('Ruler'));

    await tester.tap(inToolBarSheet(find.text('Ruler')));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(_tile('Ruler')), isSemantics(isSelected: true));
    // Nothing moves or changes size.
    expect(tester.getRect(_tile('Ruler')), before);
    expect((await _saved(tester, db)).last, ruler);
    await _tap(tester, 'Pencil');
    await closeToolBarSheet(tester);
    expect(find.byTooltip('Pencil'), findsNothing);

    // It works from the bar, and shows there that it's out.
    IconButton button() => tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Ruler'),
        matching: find.byType(IconButton),
      ),
    );
    expect(button().isSelected, isFalse);
    await tester.tap(find.byTooltip('Ruler'));
    await tester.pumpAndSettle();
    expect(find.byType(RulerOverPages), findsOne);
    expect(button().isSelected, isTrue);
    await tester.tap(find.byTooltip('Ruler'));
    await tester.pumpAndSettle();
    expect(button().isSelected, isFalse);

    await openToolBarSheet(tester);
    await _tap(tester, 'Ruler');
    expect(await _saved(tester, db), isNot(contains(ruler)));
    await closeToolBarSheet(tester);
    expect(find.byTooltip('Ruler'), findsNothing);
  });

  testWidgetsWithDatabase('everything that can go on the toolbar is there, '
      'as big as each other', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone, voice: FakeVoice());
    await openToolBarSheet(tester);
    final sizes = <Size>{};
    for (final label in [
      ..._sets,
      for (final tool in EditorTool.values) tool.label,
      for (final shortcut in ToolBarShortcut.values)
        // The editor is alone here, without room for another notebook.
        if (shortcut != ToolBarShortcut.openAnother) shortcut.label,
    ]) {
      await _show(tester, label);
      expect(_inSheet(label), findsOne, reason: label);
      sizes.add(tester.getSize(_tile(label)));
    }
    expect(sizes, hasLength(1));
    expect(find.byType(SideBySide), findsNothing);
    expect(find.text('Open another notebook'), findsNothing);
  });

  testWidgetsWithDatabase("it says what a tap does where that isn't what the "
      'button does', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone);
    await openToolBarSheet(tester);

    await _show(tester, 'Take a photo');

    expect(_inSheet('Take a photo').hitTestable(), findsOneWidget);
    expect(
      find
          .text('Tap a tool to put it on the toolbar, or to take it off.')
          .hitTestable(),
      findsOneWidget,
    );
  });

  for (final place in [ToolBarPlace.bottom, ToolBarPlace.left]) {
    testWidgetsWithDatabase('a tool just added comes into view on a full '
        'toolbar, which shows where it has more, on the ${place.name}', (
      tester,
      db,
    ) async {
      await SettingsRepository(db)
          .setToolBars(ToolBars(first: ToolBarPreferences(place: place)));
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final isSide = place == ToolBarPlace.left;
      // On its side, a phone has less room along its sides.
      await pumpEditor(
        tester,
        db,
        notebook.id,
        size: isSide ? _phone.flipped : _phone,
      );
      final fades = find.byType(ShaderMask);
      expect(fades, findsOneWidget);

      await openToolBarSheet(tester);
      for (final tool in ['Ruler', 'Protractor', 'Compass']) {
        await _tap(tester, tool);
      }
      await closeToolBarSheet(tester);

      expect(find.byTooltip('Compass').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Pen').hitTestable(), findsNothing);
      expect(fades, findsOneWidget);

      // Back to where it starts.
      await tester.drag(
        find.byTooltip('Ruler'),
        isSide ? const Offset(0, 600) : const Offset(600, 0),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Pen').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Compass').hitTestable(), findsNothing);

      await openToolBarSheet(tester);
      await _tap(tester, 'Compass');
      await _tap(tester, 'Compass');
      await closeToolBarSheet(tester);
      expect(find.byTooltip('Compass').hitTestable(), findsOneWidget);
    });
  }

  testWidgetsWithDatabase('the toolbar keeps a tool to write with', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await SettingsRepository(db).setToolBars(
      const ToolBars(
        first: ToolBarPreferences(
          buttons: [
            ToolBarButton.tool(EditorTool.pen),
            ToolBarButton.shortcut(ToolBarShortcut.calculator),
          ],
        ),
      ),
    );
    await pumpEditor(tester, db, notebook.id, size: _phone);
    await openToolBarSheet(tester);
    await _tap(tester, 'Pen');
    expect(tester.getSemantics(_tile('Pen')), isSemantics(isSelected: true));
    await _tap(tester, 'Calculator');
    await _tap(tester, 'Eraser');
    await _tap(tester, 'Pen');
    expect(tester.getSemantics(_tile('Pen')), isSemantics(isSelected: false));
    await closeToolBarSheet(tester);
    expect(await _saved(tester, db), const [
      ToolBarButton.tool(EditorTool.eraser),
    ]);
  });

  testWidgetsWithDatabase("tools that don't work here aren't offered", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    // Without a voice on the phone.
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    await openToolBarSheet(tester);
    await _show(tester, 'Recordings');
    expect(find.text('Read aloud'), findsNothing);
  });

  testWidgetsWithDatabase('what goes on the page can be a button on the bar', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await SettingsRepository(db).setToolBars(
      const ToolBars(
        first: ToolBarPreferences(
          buttons: [
            ToolBarButton.tool(EditorTool.pen),
            ToolBarButton.shortcut(ToolBarShortcut.table),
            ToolBarButton.shortcut(ToolBarShortcut.note),
            ToolBarButton.shortcut(ToolBarShortcut.link),
            ToolBarButton.shortcut(ToolBarShortcut.pageDesigns),
          ],
        ),
      ),
    );
    await pumpEditor(tester, db, notebook.id, size: _phone);
    for (final label in [
      'Add a table',
      'Add a sticky note',
      'Add a link',
      'Page designs',
    ]) {
      await tester.tap(find.byTooltip(label));
      await tester.pumpAndSettle();
      // Something is over the page.
      expect(_add.hitTestable(), findsNothing, reason: label);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_add.hitTestable(), findsOne, reason: label);
    }
  });

  for (final (name, size) in const [('phones', _phone), ('tablets', _tablet)]) {
    testWidgetsWithDatabase('a ready-made toolbar takes one tap, and Standard '
        'brings back the usual one, on $name', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: size);
      final viewModel = editorOf(tester)..setTool(EditorTool.pencil);
      await openToolBarSheet(tester);
      SemanticsNode tile(String label) => tester.getSemantics(_tile(label));
      expect(tile('Standard'), isSemantics(isSelected: true));
      expect(tile('Math'), isSemantics(isSelected: false));

      await _tap(tester, 'Math');
      expect(find.byType(AlertDialog), findsNothing);
      expect(tile('Standard'), isSemantics(isSelected: false));
      expect(tile('Math'), isSemantics(isSelected: true));
      for (final (tool, isOn) in const [('Pencil', false), ('Compass', true)]) {
        await _show(tester, tool);
        expect(tile(tool), isSemantics(isSelected: isOn));
      }
      expect(await _saved(tester, db), ReadyMadeToolBar.math.buttons);
      // What was picked isn't on it.
      expect(viewModel.tool, EditorTool.pen);

      await _tap(tester, 'Standard');
      expect(find.byType(AlertDialog), findsNothing);
      expect(await _saved(tester, db), ToolBarPreferences.standardButtons);
      await closeToolBarSheet(tester);
      expect(find.byTooltip('Pencil'), findsOne);
      expect(find.byTooltip('Compass'), findsNothing);
    });
  }

  testWidgetsWithDatabase('what the user arranged is only replaced when they '
      'say so', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone);
    await openToolBarSheet(tester);
    await _tap(tester, 'Tape');
    final theirs = await _saved(tester, db);
    expect(theirs, hasLength(ToolBarPreferences.standardButtons.length - 1));
    for (final set in _sets) {
      await _show(tester, set);
      expect(tester.getSemantics(_tile(set)), isSemantics(isSelected: false));
    }
    for (final no in [
      () => tester.tap(find.text('Cancel')),
      () => tester.tapAt(const Offset(4, 4)),
    ]) {
      await _tap(tester, 'Reading');
      expect(find.text('Replace your toolbar?'), findsOne);
      await no();
      await tester.pumpAndSettle();
      expect(await _saved(tester, db), theirs);
    }
    await _tap(tester, 'Reading');
    await tester.tap(find.text('Replace'));
    await tester.pumpAndSettle();
    // Nothing reads aloud here.
    expect(await _saved(tester, db), [
      for (final button in ReadyMadeToolBar.reading.buttons)
        if (button.shortcut != ToolBarShortcut.readAloud) button,
    ]);
    expect(
      tester.getSemantics(_tile('Reading')),
      isSemantics(isSelected: true),
    );
  });

  testWidgetsWithDatabase('a second toolbar gets what the first one has not', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await SettingsRepository(db).setToolBars(const ToolBars(hasSecond: true));
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    await tester.tap(find.widgetWithText(TextButton, 'Add tools'));
    await tester.pumpAndSettle();
    expect(find.text('Standard'), findsNothing);
    await _tap(tester, 'Math');
    await closeToolBarSheet(tester);
    final bars = editorOf(tester).toolBars;
    expect(bars.first.buttons, ToolBarPreferences.standardButtons);
    expect(bars.second.buttons, const [
      ToolBarButton.shortcut(ToolBarShortcut.ruler),
      ToolBarButton.shortcut(ToolBarShortcut.protractor),
      ToolBarButton.shortcut(ToolBarShortcut.compass),
      ToolBarButton.shortcut(ToolBarShortcut.calculator),
    ]);
    for (final tool in ['Pen', 'Ruler', 'Calculator']) {
      expect(find.byTooltip(tool).hitTestable(), findsOne);
    }
  });

  testWidgetsWithDatabase("Drawing has the colors on a phone's toolbar too, "
      'until another takes its place', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone);
    bool? colors() => editorOf(tester).toolBars.first.quickPicks;
    await openToolBarSheet(tester);
    await _tap(tester, 'Drawing');
    expect(colors(), isTrue);
    await closeToolBarSheet(tester);
    await openToolBarSheet(tester, arrange: true);
    final colorsHere = find.widgetWithText(
      SwitchListTile,
      'Colors and sizes on the toolbar',
    );
    expect(tester.widget<SwitchListTile>(colorsHere).value, isTrue);
    await tester.tap(inToolBarSheet(find.text('Add tools')));
    await tester.pumpAndSettle();
    await _tap(tester, 'Math');
    expect(colors(), isNull);
  });
}
