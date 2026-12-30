import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/core/side_scroll.dart';
import 'package:lockin_z/ui/editor/widgets/named_button.dart';
import 'package:lockin_z/ui/editor/widgets/selection_bar.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/drawing_tools.dart';
import '../../helpers/editor.dart';
import '../../helpers/fonts.dart';

const _phone = Size(412, 915);
const _tablet = Size(800, 1280);

/// [name] under its icon, not in a sheet over the notebook.
Finder _name(String name) =>
    find.descendant(of: find.byType(NamedIcon), matching: find.text(name));

/// How much of [button] on the toolbar can be seen, from 0 to 1.
double _shown(WidgetTester tester, String button) {
  final rect = tester.getRect(find.byTooltip(button));
  final bar = tester.getRect(find.byType(SideScroll));
  return ((bar.right - rect.left) / rect.width).clamp(0, 1);
}

void main() {
  setUpAll(loadRealFonts);

  for (final (name, size) in const [('phones', _phone), ('tablets', _tablet)]) {
    testWidgetsWithDatabase('the icons have their names under them until one '
        'switch hides them, on $name', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: size);
      const top = ['Web', 'Record', 'Bookmark', 'Undo', 'Redo', 'More'];
      const tools = ['Scroll', 'Pen', 'Highlight', 'Lasso', 'Add tools'];
      for (final name in [...top, ...tools]) {
        expect(_name(name), findsOneWidget, reason: name);
      }

      await openToolBarSheet(tester, arrange: true);
      await tapInToolBarSheet(tester, find.text('Names under the icons'));
      await closeToolBarSheet(tester);

      expect(find.byType(NamedIcon), findsNothing);
      // They still say what they are when they're held, and to screen readers.
      expect(find.byTooltip('Highlighter'), findsOneWidget);
      expect(find.byTooltip('Web search'), findsOneWidget);
      expect((await SettingsRepository(db).toolPreferences()).iconNames, false);
    });
  }

  testWidgetsWithDatabase('a phone shows as many tools as fit with a name, and '
      'half of another, so it is clear that there are more', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    for (final width in [320.0, 360.0, 412.0, 480.0]) {
      await pumpEditor(tester, db, notebook.id, size: Size(width, 915));
      final shares = [
        for (final tool in EditorTool.values)
          if (tool != EditorTool.laser) _shown(tester, tool.label),
      ];
      final cut = shares.where((share) => share > 0 && share < 1);
      expect(cut.single, inInclusiveRange(0.4, 0.6), reason: '$width');
      // Wide enough to hit.
      expect(
        tester.getSize(find.byTooltip('Pen')).width,
        greaterThanOrEqualTo(44),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });

  testWidgetsWithDatabase('tablets have room for every tool, name and color', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    for (final tool in EditorTool.values) {
      if (tool != EditorTool.laser) expect(_shown(tester, tool.label), 1);
    }
    expect(find.byType(ShaderMask), findsNothing);
  });

  testWidgetsWithDatabase(
    'the picked tool is in sight when the notebook opens, '
    'and when another is picked',
    (tester, db) async {
      await SettingsRepository(db)
          .setToolPreferences(const ToolPreferences(tool: EditorTool.text));
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: _phone);
      expect(_shown(tester, 'Text'), 1);
      expect(find.byTooltip('Text').hitTestable(), findsOneWidget);

      // One that shows only in part comes in whole when it's tapped.
      await tester.drag(find.byTooltip('Text'), const Offset(400, 0));
      await tester.pumpAndSettle();
      final cut = EditorTool.values.firstWhere((tool) {
        final shown = tool == EditorTool.laser ? 1 : _shown(tester, tool.label);
        return shown < 1;
      });
      await tester.tapAt(
        tester.getRect(find.byTooltip(cut.label)).centerLeft +
            const Offset(8, 0),
      );
      await tester.pumpAndSettle();
      expect(_shown(tester, cut.label), 1);
    },
  );

  testWidgetsWithDatabase("the bar for what's picked has names, and is as big "
      'without them', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    await drawThrough(tester, const [Offset(300, 500), Offset(420, 560)]);
    await tapOnToolBar(tester, 'Lasso');
    await drawThrough(tester, const [
      Offset(250, 450),
      Offset(480, 450),
      Offset(480, 620),
      Offset(250, 620),
      Offset(250, 450),
    ]);
    final bar = find.byType(SelectionBar);
    expect(bar, findsOneWidget);
    for (final name in ['Cut', 'Copy', 'Colors', 'Turn', 'Delete', 'Close']) {
      expect(
        find.descendant(of: bar, matching: _name(name)),
        findsOneWidget,
        reason: name,
      );
    }
    final size = tester.getSize(bar);

    await openToolBarSheet(tester, arrange: true);
    await tapInToolBarSheet(tester, find.text('Names under the icons'));
    await closeToolBarSheet(tester);
    expect(find.descendant(of: bar, matching: find.text('Copy')), findsNothing);
    expect(tester.getSize(bar), size);
  });

  testWidgetsWithDatabase('a bar along the side has the names too', (
    tester,
    db,
  ) async {
    await SettingsRepository(db).setToolBars(
      const ToolBars(first: ToolBarPreferences(place: ToolBarPlace.left)),
    );
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _phone.flipped);
    expect(_name('Pencil'), findsOneWidget);
    expect(tester.getSize(find.byTooltip('Pencil')).width, 48);
  });

  testWidgets('all names in a bar are one size, which the longest fits', (
    tester,
  ) async {
    final names = {
      for (final tool in EditorTool.values) tool.label: tool.shortLabel,
      for (final shortcut in ToolBarShortcut.values)
        shortcut.label: shortcut.shortLabel,
    };
    for (final (text, bold) in [(1.0, false), (1.0, true), (2.0, false)]) {
      for (final width in [44.0, 48.0, 56.0]) {
        final what = 'text $text, bold $bold, buttons $width';
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                textScaler: TextScaler.linear(text),
                boldText: bold,
              ),
              child: IconNames(
                areShown: true,
                child: EvenNames(
                  names: [...names.values],
                  width: width,
                  child: Wrap(
                    children: [
                      for (final MapEntry(key: label, value: name)
                          in names.entries)
                        SizedBox(
                          width: width,
                          height: 48,
                          child: NamedButton(
                            label: label,
                            name: name,
                            icon: const Icon(Icons.edit),
                            onPressed: () {},
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final heights = <String>{};
        for (final MapEntry(key: label, value: name) in names.entries) {
          expect(tester.getSize(find.byTooltip(label)), Size(width, 48));
          final written = tester.getRect(_name(name).first);
          expect(written.width, lessThanOrEqualTo(width), reason: name);
          heights.add(written.height.toStringAsFixed(1));
        }
        expect(heights, hasLength(1), reason: what);
        expect(double.parse(heights.single), greaterThan(11.5), reason: what);
      }
    }
  });

  testWidgetsWithDatabase('the usual names are as big as in other apps, on '
      'every device', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    for (final size in const [
      Size(360, 780),
      _phone,
      _tablet,
      Size(1280, 800),
    ]) {
      await pumpEditor(tester, db, notebook.id, size: size);
      final sizes = {
        for (final name in tester.widgetList<Text>(
          find.descendant(
            of: find.byType(NamedIcon),
            matching: find.byType(Text),
          ),
        ))
          name.style!.fontSize,
      };
      expect(sizes, everyElement(closeTo(10, 0.1)), reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a screen reader says a name once', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: IconNames(
          areShown: true,
          child: NamedButton(
            label: 'Web search',
            name: 'Web',
            icon: const Icon(Icons.language),
            onPressed: () {},
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Web'), findsNothing);
    expect(
      tester.getSemantics(find.byType(IconButton)),
      isSemantics(tooltip: 'Web search', isButton: true),
    );
    semantics.dispose();
  });
}
