import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/image_drop.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/side_by_side.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_bars.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/editor_screen.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_list_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/hostile_notebook.dart';
import '../../helpers/images.dart';
import '../../helpers/files.dart';
import '../../helpers/recording.dart';

const _tablet = Size(1280, 800);
const _phone = Size(412, 915);

late GoRouter _router;

/// Starts the app on a screen of [size], with the notebooks Biology and
/// Chemistry.
Future<(Notebook, Notebook)> _start(
  WidgetTester tester,
  AppDatabase db, {
  Size size = _tablet,
  FakeRecordingParts? recordings,
  ImageRepository? images,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final notebooks = NotebookRepository(db);
  final biology = await notebooks.createNotebook('Biology');
  final chemistry = await notebooks.createNotebook('Chemistry');
  await pumpApp(
    tester,
    db,
    recordings: recordings?.repository(db),
    images: images,
  );
  _router = GoRouter.of(tester.element(find.byType(NotebookListScreen)));
  return (biology, chemistry);
}

Future<void> _open(WidgetTester tester, String first, [String? beside]) async {
  _router.go(Routes.notebook(first, beside: beside));
  await _settle(tester);
}

/// Waits until what's open has loaded, which takes real time when something
/// is being saved.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await readFilesUntil(tester, () async {
    await tester.pump(const Duration(milliseconds: 100));
    return find
        .byType(EditorScreen, skipOffstage: false)
        .evaluate()
        .every((editor) => !editor.read<EditorViewModel>().isLoading);
  });
  await tester.pumpAndSettle();
}

/// Closes the app, as its notebooks save then.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

/// The editor whose notebook is called [title], also if it's hidden.
Finder _editor(String title) => find.ancestor(
  of: find.text(title, skipOffstage: false),
  matching: find.byType(EditorScreen, skipOffstage: false),
);

Rect _place(WidgetTester tester, String title) =>
    tester.getRect(_editor(title));

EditorViewModel _viewModel(WidgetTester tester, String title) =>
    tester.element(_editor(title)).read<EditorViewModel>();

/// [finder] in the notebook called [title].
Finder _in(String title, Finder finder) =>
    find.descendant(of: _editor(title), matching: finder);

/// Taps [item] in the menu of the notebook called [title].
Future<void> _menu(WidgetTester tester, String title, String item) async {
  await pickInMenu(
    tester,
    item,
    button: _in(title, find.byTooltip('More options')),
  );
  // Lets the database find the other notebooks.
  await readFiles(tester);
  await _settle(tester);
}

/// The line between the notebooks.
Offset _line(WidgetTester tester) =>
    tester.getCenter(find.bySemanticsLabel('Room for the first notebook'));

List<String> _shown() =>
    Routes.notebooksAt(_router.routerDelegate.currentConfiguration.uri);

void main() {
  group('two notebooks', () {
    testWidgetsWithDatabase('are side by side on a tablet on its side, and one '
        'above the other held upright', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);

      expect(_place(tester, 'Biology'), const Rect.fromLTRB(0, 0, 630, 800));
      expect(
        _place(tester, 'Chemistry'),
        const Rect.fromLTRB(650, 0, 1280, 800),
      );
      expect(find.byType(PageScroller), findsNWidgets(2));

      tester.view.physicalSize = _tablet.flipped;
      await tester.pumpAndSettle();
      expect(_place(tester, 'Biology'), const Rect.fromLTRB(0, 0, 800, 630));
      expect(
        _place(tester, 'Chemistry'),
        const Rect.fromLTRB(0, 650, 800, 1280),
      );
      await _end(tester);
    });

    testWidgetsWithDatabase('are one above the other on a phone, clear of its '
        'own bars', (tester, db) async {
      tester.view
        ..padding = const FakeViewPadding(top: 40, bottom: 48)
        ..viewPadding = const FakeViewPadding(top: 40, bottom: 48);
      final (biology, chemistry) = await _start(tester, db, size: _phone);
      await _open(tester, biology.id, chemistry.id);

      final above = _place(tester, 'Biology');
      final below = _place(tester, 'Chemistry');
      expect((above.top, below.bottom), (0, 915));
      expect(below.top - above.bottom, SideBySidePlaces.line);
      // Each has as much of what's between the phone's bars.
      expect(above.height - 40, below.height - 48);
      // The tools are along the bottom of each, clear of the phone's bar.
      final tools = tester
          .widgetList<CompactToolBar>(find.byType(CompactToolBar))
          .length;
      expect(tools, 2);
      expect(
        tester.getRect(_in('Biology', find.byType(CompactToolBar))).bottom,
        above.bottom,
      );
      expect(
        tester.getRect(_in('Chemistry', find.byType(CompactToolBar))).bottom,
        915 - 48,
      );
      await _end(tester);
    });

    testWidgetsWithDatabase('open from the menu, and the first stays as it '
        'was', (tester, db) async {
      final (biology, _) = await _start(tester, db);
      for (var i = 0; i < 6; i++) {
        await PageRepository(db).insertPage(
          NotebookPage(
            id: hostileId(i),
            notebookId: biology.id,
            position: i + 1,
          ),
        );
      }
      await _open(tester, biology.id);
      final before = _viewModel(tester, 'Biology');
      await before.setDrawWithFinger(false);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageScroller), const Offset(0, -3000));
      await tester.pumpAndSettle();
      final page = before.currentPage;
      expect(page, greaterThan(0));

      await _menu(tester, 'Biology', 'Split screen');
      expect(find.text('Open in split screen'), findsOneWidget);
      // Not the one that's open.
      expect(find.widgetWithText(ListTile, 'Biology'), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Chemistry'));
      await _settle(tester);

      expect(_viewModel(tester, 'Biology'), same(before));
      // It shows the same place, of which more fits now.
      expect(before.currentPage, closeTo(page, 1));
      expect(_place(tester, 'Biology').width, 630);
      expect(_place(tester, 'Chemistry').left, 650);
      expect(find.text('Open in split screen'), findsNothing);
      await _end(tester);
    });

    testWidgetsWithDatabase('open from a button above the page on a tablet', (
      tester,
      db,
    ) async {
      final (biology, _) = await _start(tester, db);
      await _open(tester, biology.id);
      final button = find.byTooltip('Split screen');
      await tester.tap(button);
      await tester.pumpAndSettle();
      await readFiles(tester);
      await _settle(tester);
      await tester.tap(find.widgetWithText(ListTile, 'Chemistry'));
      await _settle(tester);
      expect(find.byType(EditorScreen), findsNWidgets(2));
      expect(button, findsNothing);

      await tester.tap(find.byTooltip('Close this notebook'));
      await _settle(tester);
      expect(button, findsOneWidget);
      await _end(tester);
    });

    testWidgetsWithDatabase('open from the toolbar on a phone, for those who '
        'put a button there', (tester, db) async {
      await SettingsRepository(db).setToolBars(
        const ToolBars(
          first: ToolBarPreferences(
            buttons: [
              ToolBarButton.tool(EditorTool.pen),
              ToolBarButton.shortcut(ToolBarShortcut.openAnother),
            ],
          ),
        ),
      );
      final (biology, _) = await _start(tester, db, size: _phone);
      await _open(tester, biology.id);
      // Not above the page too, where a phone has little room.
      final button = find.byTooltip('Split screen');
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: find.byType(CompactToolBar), matching: button),
        findsOneWidget,
      );
      final icons = find.byIcon(LucideIcons.columns2);
      List<double> strengths() => [
        for (final icon in icons.evaluate()) IconTheme.of(icon).color!.a,
      ];
      expect(strengths(), [1]);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await readFiles(tester);
      await _settle(tester);
      await tester.tap(find.widgetWithText(ListTile, 'Chemistry'));
      await _settle(tester);
      expect(find.byType(EditorScreen), findsNWidgets(2));

      // With two open there's no room for a third, and it looks that way.
      expect(strengths(), [lessThan(0.5), lessThan(0.5)]);
      final buttons = tester.widgetList<IconButton>(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Split screen',
        ),
      );
      expect(buttons, hasLength(2));
      expect(buttons.map((button) => button.onPressed), everyElement(isNull));
      await _end(tester);
    });

    testWidgetsWithDatabase('can be one that is new, for notes in the same '
        'folder', (tester, db) async {
      final (biology, _) = await _start(tester, db);
      final settings = SettingsRepository(db);
      final school = Folder(
        id: 'school',
        name: 'School',
        createdAt: DateTime.utc(2026),
      );
      await settings.setLibrary(
        const Library().withFolder(school).withNotebookIn(biology.id, 'school'),
      );
      await _open(tester, biology.id);

      await _menu(tester, 'Biology', 'Split screen');
      await tester.tap(find.text('New notebook'));
      await readFiles(tester);
      await _settle(tester);

      expect(_place(tester, 'Notes on Biology').left, 650);
      final made = (await db.select(db.notebooks).get()).last;
      expect(made.title, 'Notes on Biology');
      expect((await settings.library()).folderOf(made.id), 'school');
      await _end(tester);
    });

    testWidgetsWithDatabase('trade places, turn and close, and stay as they '
        'were', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);
      final viewModel = _viewModel(tester, 'Chemistry');

      await _menu(tester, 'Biology', 'Swap places');
      expect(_place(tester, 'Chemistry').left, 0);
      expect(_place(tester, 'Biology').left, 650);
      expect(_shown(), [chemistry.id, biology.id]);

      await _menu(tester, 'Biology', 'Put one above the other');
      expect(_place(tester, 'Chemistry'), const Rect.fromLTRB(0, 0, 1280, 390));
      expect(_place(tester, 'Biology').top, 410);
      await _menu(tester, 'Chemistry', 'Put side by side');
      expect(_place(tester, 'Biology').left, 650);

      await tester.tap(find.byTooltip('Close this notebook'));
      await tester.pumpAndSettle();
      expect(_editor('Biology'), findsNothing);
      expect(_place(tester, 'Chemistry'), Offset.zero & _tablet);
      expect(_viewModel(tester, 'Chemistry'), same(viewModel));
      expect(_shown(), [chemistry.id]);

      // From the menu, the first one closes as well.
      await _open(tester, chemistry.id, biology.id);
      await _menu(tester, 'Chemistry', 'Close this notebook');
      expect(_place(tester, 'Biology'), Offset.zero & _tablet);
      expect(_shown(), [biology.id]);
      await _end(tester);
    });

    testWidgetsWithDatabase('leave together with Back', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);

      // Only the first has it.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNothing);
      expect(find.byType(NotebookListScreen), findsOneWidget);
      await _end(tester);
    });

    testWidgetsWithDatabase('open from the home screen when two are picked', (
      tester,
      db,
    ) async {
      final (biology, chemistry) = await _start(tester, db);
      await tester.longPress(find.text('Chemistry'));
      await tester.pumpAndSettle();
      expect(find.text('Open both'), findsNothing);
      await tester.tap(find.text('Biology'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open both'));
      await _settle(tester);

      expect(_shown(), [chemistry.id, biology.id]);
      expect(find.byType(EditorScreen), findsNWidgets(2));
      await _end(tester);
    });

    testWidgetsWithDatabase('are never the same one, or one that is gone', (
      tester,
      db,
    ) async {
      final (biology, _) = await _start(tester, db);
      await _open(tester, biology.id, biology.id);
      expect(find.byType(EditorScreen), findsOneWidget);
      expect(_place(tester, 'Biology'), Offset.zero & _tablet);

      await _open(tester, biology.id, hostileId(7));
      expect(find.text('This notebook no longer exists.'), findsOneWidget);
      expect(_place(tester, 'Biology').width, 630);
      await tester.tap(find.byTooltip('Close this notebook'));
      await tester.pumpAndSettle();
      expect(find.text('This notebook no longer exists.'), findsNothing);
      expect(_place(tester, 'Biology'), Offset.zero & _tablet);
      await _end(tester);
    });
  });

  group('the line between them', () {
    testWidgetsWithDatabase('gives one more room, which is remembered', (
      tester,
      db,
    ) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);

      await tester.dragFrom(_line(tester), const Offset(126, 0));
      await tester.pumpAndSettle();
      expect(_place(tester, 'Biology').width, closeTo(756, 0.01));
      expect(_place(tester, 'Chemistry').left, closeTo(776, 0.01));

      await _open(tester, biology.id);
      await _open(tester, biology.id, chemistry.id);
      expect(_place(tester, 'Biology').width, closeTo(756, 0.01));
      expect(
        (await SettingsRepository(db).sideBySide()).share,
        closeTo(0.6, 1e-6),
      );

      // Never too little of either.
      await tester.dragFrom(_line(tester), const Offset(330, 0));
      await tester.pumpAndSettle();
      expect(
        _place(tester, 'Chemistry').width,
        greaterThanOrEqualTo(SideBySidePlaces.leastWidth - 0.01),
      );

      await tester.tapAt(_line(tester));
      await tester.pump(kDoubleTapMinTime);
      await tester.tapAt(_line(tester));
      await tester.pumpAndSettle();
      expect(_place(tester, 'Biology').width, 630);
      await _end(tester);
    });

    testWidgetsWithDatabase('closes the one it is pushed over', (
      tester,
      db,
    ) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);

      final drag = await tester.startGesture(_line(tester));
      await drag.moveBy(const Offset(-300, 0));
      await tester.pump();
      expect(find.text('Let go to close'), findsNothing);
      await drag.moveBy(const Offset(-260, 0));
      await tester.pump();
      expect(find.text('Let go to close'), findsOneWidget);
      // Back again, and nothing closes.
      await drag.moveBy(const Offset(400, 0));
      await tester.pump();
      expect(find.text('Let go to close'), findsNothing);
      await drag.up();
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNWidgets(2));

      await tester.dragFrom(_line(tester), const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(_editor('Biology'), findsNothing);
      expect(_place(tester, 'Chemistry'), Offset.zero & _tablet);
      // The room each gets stays as it was.
      expect(
        (await SettingsRepository(db).sideBySide()).share,
        inInclusiveRange(0.3, 0.5),
      );

      await _open(tester, chemistry.id, biology.id);
      await tester.dragFrom(_line(tester), const Offset(900, 0));
      await tester.pumpAndSettle();
      expect(_shown(), [chemistry.id]);
      await _end(tester);
    });

    testWidgetsWithDatabase("doesn't move with the hand of a pen", (
      tester,
      db,
    ) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);

      final hand = await tester.startGesture(_line(tester));
      final pen = await tester.startGesture(
        tester.getCenter(_in('Biology', find.byType(PageCanvas))),
        kind: PointerDeviceKind.stylus,
      );
      await hand.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(_place(tester, 'Biology').width, 630);
      await pen.up();
      await hand.up();
      await tester.pumpAndSettle();
      expect(_place(tester, 'Biology').width, 630);
      await _end(tester);
    });
  });

  group('where there is no room for two', () {
    testWidgetsWithDatabase('the one touched last shows, and the menu brings '
        'the other', (tester, db) async {
      final (biology, chemistry) = await _start(
        tester,
        db,
        size: const Size(400, 420),
      );
      await _open(tester, biology.id, chemistry.id);
      expect(find.text('Chemistry'), findsOneWidget);
      expect(find.text('Biology'), findsNothing);

      await _menu(tester, 'Chemistry', 'Show the other notebook');
      expect(find.text('Biology'), findsOneWidget);
      expect(find.text('Chemistry'), findsNothing);

      // Both are back when there's room again.
      tester.view.physicalSize = _phone;
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNWidgets(2));
      await _end(tester);
    });

    testWidgetsWithDatabase('such as above the keyboard, the one typed in has '
        'it', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db, size: _phone);
      await _open(tester, biology.id, chemistry.id);
      await pickInMenu(
        tester,
        'Find in notebook',
        button: _in('Biology', find.byTooltip('More options')),
      );

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expect(_place(tester, 'Biology'), const Rect.fromLTRB(0, 0, 412, 595));
      expect(find.text('Chemistry'), findsNothing);

      // What's typed over them leaves them as they are.
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      final above = _place(tester, 'Biology');
      expect(find.text('Chemistry'), findsOneWidget);
      final context = tester.element(_editor('Biology'));
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(content: TextField()),
        ),
      );
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expect(_place(tester, 'Biology'), above);
      Navigator.of(context).pop();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await _end(tester);
    });
  });

  group('what is done in one', () {
    testWidgetsWithDatabase('with its pens goes for the other, but each keeps '
        'its tool', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);
      final left = _viewModel(tester, 'Biology');
      final right = _viewModel(tester, 'Chemistry');

      await tester.tap(_in('Biology', find.byTooltip('Highlighter')));
      await tester.pumpAndSettle();
      expect(left.tool, EditorTool.highlighter);
      expect(right.tool, EditorTool.pen);

      left
        ..setSizeOf(EditorTool.pen, 7)
        ..setColorOf(EditorTool.pen, 0xFF00AA00);
      right
        ..setToolBar(
          WhichToolBar.first,
          right.toolBars.first.copyWith(place: ToolBarPlace.bottom),
        )
        ..setSecondToolBar(true)
        ..setToolBarButtons(WhichToolBar.second, const [
          ToolBarButton.shortcut(ToolBarShortcut.ruler),
        ]);
      await tester.pumpAndSettle();
      expect(right.sizeOf(EditorTool.pen), 7);
      expect(right.colorOf(EditorTool.pen), 0xFF00AA00);
      expect(right.tool, EditorTool.pen);
      expect(left.toolBars.first.place, ToolBarPlace.bottom);
      // The second one is there for both.
      expect(_in('Biology', find.byTooltip('Ruler')), findsOne);
      expect(_in('Chemistry', find.byTooltip('Ruler')), findsOne);
      expect(left.tool, EditorTool.highlighter);

      // What was changed on the left is still there after a change on the
      // right.
      right.setSizeOf(EditorTool.eraser, 30);
      await left.saved;
      await right.saved;
      final saved = await SettingsRepository(db).toolPreferences();
      expect(saved.sizeOf(EditorTool.pen), 7);
      expect(saved.sizeOf(EditorTool.eraser), 30);
      await _end(tester);
    });

    testWidgetsWithDatabase('by a pen keeps the hand from drawing in the '
        'other', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);
      final left = _viewModel(tester, 'Biology');
      final right = _viewModel(tester, 'Chemistry');
      final page = tester.getCenter(_in('Biology', find.byType(PageCanvas)));
      final other = tester.getCenter(_in('Chemistry', find.byType(PageCanvas)));
      Future<int> strokes(Notebook notebook) async {
        final pages = await PageRepository(db).getPages(notebook.id);
        final all = await db.select(db.strokes).get();
        return all.where((stroke) => stroke.pageId == pages.first.id).length;
      }

      // The hand lands before the pen, which it doesn't know yet.
      final hand = await tester.startGesture(other);
      await hand.moveBy(const Offset(20, 20));
      final pen = await tester.startGesture(
        page,
        kind: PointerDeviceKind.stylus,
      );
      await pen.moveBy(const Offset(40, 0));
      await hand.moveBy(const Offset(20, 20));
      await pen.up();
      await hand.up();
      await tester.pumpAndSettle();
      expect((left.drawWithFinger, right.drawWithFinger), (false, false));
      expect(find.textContaining('Pen detected.'), findsOneWidget);
      await left.saved;
      await right.saved;
      expect((await strokes(biology), await strokes(chemistry)), (1, 0));

      // The user lets fingers draw, but not the hand under the pen.
      await right.setDrawWithFinger(true);
      expect(left.drawWithFinger, isFalse);
      final again = await tester.startGesture(
        page,
        kind: PointerDeviceKind.stylus,
      );
      final resting = await tester.startGesture(other);
      await resting.moveBy(const Offset(30, 30));
      await again.moveBy(const Offset(0, 40));
      await again.up();
      await resting.up();
      await tester.pumpAndSettle();
      await left.saved;
      await right.saved;
      expect((await strokes(biology), await strokes(chemistry)), (2, 0));

      await tester.dragFrom(other, const Offset(30, 30));
      await tester.pumpAndSettle();
      await right.saved;
      expect(await strokes(chemistry), 1);
      await _end(tester);
    });

    testWidgetsWithDatabase('with keys goes to the one touched last', (
      tester,
      db,
    ) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);
      final left = _viewModel(tester, 'Biology');
      final right = _viewModel(tester, 'Chemistry');
      for (final title in ['Biology', 'Chemistry']) {
        await tester.drag(
          _in(title, find.byType(PageCanvas)),
          const Offset(30, 30),
        );
        await tester.pumpAndSettle();
      }
      Future<void> undo() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
      }

      expect((left.canUndo, right.canUndo), (true, true));
      await undo();
      expect((left.canUndo, right.canUndo), (true, false));

      // The one that's left has them at once.
      await tester.tap(find.byTooltip('Close this notebook'));
      await tester.pumpAndSettle();
      await undo();
      expect(left.canUndo, isFalse);
      await _end(tester);
    });

    testWidgetsWithDatabase('is told in that one only', (tester, db) async {
      final parts = FakeRecordingParts();
      final (biology, chemistry) = await _start(tester, db, recordings: parts);
      await _open(tester, biology.id, chemistry.id);

      await tester.tap(_in('Chemistry', find.byTooltip('Record')));
      await tester.pumpAndSettle();
      expect(parts.recorder.captures, hasLength(1));

      // There's one microphone.
      await tester.tap(_in('Biology', find.byTooltip('Record')));
      await tester.pumpAndSettle();
      expect(parts.recorder.captures, hasLength(1));
      const told = "You're recording in the other notebook. Stop that first.";
      expect(find.text(told), findsOneWidget);
      expect(_in('Biology', find.text(told)), findsOneWidget);

      await tester.tap(_in('Chemistry', find.byTooltip('Stop recording')));
      await tester.pumpAndSettle();
      expect(_in('Chemistry', find.text('Recording saved.')), findsOneWidget);
      expect(find.text('Recording saved.'), findsOneWidget);
      await tester.tap(_in('Biology', find.byTooltip('Record')));
      await tester.pumpAndSettle();
      expect(parts.recorder.captures, hasLength(2));
      expect(_viewModel(tester, 'Biology').isRecording, isTrue);

      // Closing the notebook ends its recording, as leaving it does.
      await _menu(tester, 'Biology', 'Close this notebook');
      expect(parts.recorder.captures.last.stopped, isTrue);
      await _end(tester);
    });

    testWidgetsWithDatabase('with a picture dropped on it stays in it', (
      tester,
      db,
    ) async {
      final temp = Directory.systemTemp.createTempSync('lockin_test');
      addTearDown(() => temp.deleteSync(recursive: true));
      final capture = File('${temp.path}/capture.png')
        ..writeAsBytesSync(fakeImage(200, 100));
      final dropped = FakeDroppedImages();
      final (biology, chemistry) = await _start(
        tester,
        db,
        images: ImageRepository(
          db,
          MemoryImageStore(),
          decoder: FakePictureDecoder(),
          droppedImages: dropped,
        ),
      );
      await _open(tester, biology.id, chemistry.id);
      (int, int) pictures() => (
        _viewModel(tester, 'Biology').pages.single.images.value.length,
        _viewModel(tester, 'Chemistry').pages.single.images.value.length,
      );

      Future<void> dropAt(Offset at) async {
        final (left, right) = pictures();
        dropped.drop(
          ImageDrop(
            x: at.dx,
            y: at.dy,
            files: [(path: capture.path, name: 'Capture.png')],
          ),
        );
        await readFilesUntil(tester, () async {
          // It waits for what was added before to be saved.
          await tester.pump(const Duration(milliseconds: 100));
          final (leftNow, rightNow) = pictures();
          return leftNow + rightNow > left + right;
        });
        // Were it added twice, the second would come now.
        await readFiles(tester);
        await tester.pumpAndSettle();
      }

      await dropAt(tester.getCenter(_editor('Chemistry')));
      expect(pictures(), (0, 1));
      await dropAt(tester.getCenter(_editor('Biology')));
      expect(pictures(), (1, 1));
      // Between them, it's not lost and not added twice.
      await dropAt(_line(tester));
      expect(pictures(), (1, 2));
      await _end(tester);
    });
  });

  group('over both', () {
    testWidgetsWithDatabase("one's study tools open, and Back shows both "
        'again', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id, chemistry.id);
      final left = _viewModel(tester, 'Biology');

      await _menu(tester, 'Chemistry', 'Study guide');
      expect(find.byType(EditorScreen), findsNothing);
      expect(_router.state.uri.path, Routes.studyPath(chemistry.id));
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNWidgets(2));
      expect(_viewModel(tester, 'Biology'), same(left));
      await _end(tester);
    });

    testWidgetsWithDatabase('web search opens', (tester, db) async {
      final (biology, chemistry) = await _start(tester, db);
      await _open(tester, biology.id);
      // Beside the pages of one on a tablet.
      await tester.tap(find.byTooltip('Web search'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close web search'), findsWidgets);

      await _open(tester, biology.id, chemistry.id);
      expect(find.byTooltip('Close web search'), findsNothing);
      expect(find.byType(PageScroller), findsNWidgets(2));
      await tester.tap(_in('Chemistry', find.byTooltip('Web search')));
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNothing);
      await _end(tester);
    });
  });

  testWidgetsWithDatabase('what the top bar has no room for is in the menu', (
    tester,
    db,
  ) async {
    final (biology, chemistry) = await _start(
      tester,
      db,
      recordings: FakeRecordingParts(),
    );
    await SettingsRepository(db).setSideBySide(
      const SideBySideSettings().withStacked(false, room: const Size(616, 700)),
    );
    await _open(tester, biology.id, chemistry.id);
    // A phone that unfolds, held upright.
    tester.view.physicalSize = const Size(616, 700);
    await tester.pumpAndSettle();
    expect(_place(tester, 'Biology').width, 298);
    expect(find.byTooltip('Web search'), findsNothing);
    expect(find.byTooltip('Bookmarks'), findsNWidgets(2));
    await tester.tap(_in('Biology', find.byTooltip('More options')));
    await tester.pumpAndSettle();
    expect(find.text('Web search'), findsOneWidget);
    expect(find.text('Bookmarks'), findsNothing);
    await tester.tapAt(const Offset(610, 690));
    await tester.pumpAndSettle();

    await tester.tap(_in('Biology', find.byTooltip('Record')));
    await tester.pumpAndSettle();
    expect(_in('Biology', find.byTooltip('Bookmarks')), findsNothing);
    await _menu(tester, 'Biology', 'Bookmarks');
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.tapAt(const Offset(300, 20));
    await tester.pumpAndSettle();
    await _end(tester);
  });
}
