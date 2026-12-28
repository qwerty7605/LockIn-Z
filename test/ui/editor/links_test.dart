import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/page_overview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/files.dart';

void main() {
  /// Waits for what's read from the database too, which takes real time.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await readFiles(tester);
    await tester.pumpAndSettle();
  }

  Future<Notebook> withPages(AppDatabase db, String title, int count) async {
    final notebook = await NotebookRepository(db).createNotebook(title);
    for (var i = 1; i < count; i++) {
      await PageRepository(db).insertPage(
        NotebookPage(
          id: const Uuid().v7(),
          notebookId: notebook.id,
          position: i,
        ),
      );
    }
    return notebook;
  }

  Future<void> open(WidgetTester tester, AppDatabase db, String id) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, db);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(Routes.notebook(id));
    await settle(tester);
  }

  /// Closes the app, as its notebooks save then.
  Future<void> end(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  EditorViewModel editor(WidgetTester tester) =>
      tester.element(find.byType(PageCanvas).first).read<EditorViewModel>();

  /// Waits until notebook [id] is open, and nothing else.
  Future<void> opens(WidgetTester tester, String id) async {
    await readFilesUntil(tester, () async {
      await tester.pump(const Duration(milliseconds: 100));
      return find.byType(PageCanvas).evaluate().isNotEmpty &&
          editor(tester).notebookId == id;
    });
    await settle(tester);
    expect(editor(tester).notebookId, id);
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await readFilesUntil(tester, () async {
      await tester.pump(const Duration(milliseconds: 100));
      return what.evaluate().isNotEmpty;
    });
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await settle(tester);
  }

  Future<void> addLink(WidgetTester tester, String where) async {
    await tap(tester, find.byTooltip('More options'));
    await tap(tester, find.text('Add a link'));
    await tap(tester, find.text(where));
  }

  /// Taps [text] where it shows on the first page.
  Future<void> tapText(
    WidgetTester tester,
    PageText text, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    final canvas = tester.getRect(find.byType(PageCanvas).first);
    final scale = canvas.width / editor(tester).pages.first.width;
    await tester.tapAt(
      canvas.topLeft +
          Offset(text.x + text.width / 2, text.y + text.height / 2) * scale,
      kind: kind,
    );
    await settle(tester);
  }

  testWidgetsWithDatabase('a link goes to a page of the notebook, and back', (
    tester,
    db,
  ) async {
    final notebook = await withPages(db, 'Biology', 3);
    await open(tester, db, notebook.id);
    final viewModel = editor(tester);
    await addLink(tester, 'A page of this notebook');
    expect(find.text('Link to which page?'), findsOneWidget);
    expect(find.text('Pick pages'), findsNothing);
    final third = viewModel.pages[2].pageId;
    await tap(
      tester,
      find.descendant(
        of: find.byType(PageOverview),
        matching: find.byKey(ValueKey(third)),
      ),
    );

    // It's text on the page, selected, that says where it leads.
    final text = viewModel.selectedText!;
    expect(text.content, 'Page 3');
    expect(text.link?.pageId, third);
    viewModel.clearSelection();
    await tester.pumpAndSettle();

    // Whatever draws, a tap follows it, and leaves no dot.
    for (final (tool, kind) in [
      (EditorTool.pen, PointerDeviceKind.touch),
      (EditorTool.pen, PointerDeviceKind.stylus),
      (EditorTool.highlighter, PointerDeviceKind.stylus),
    ]) {
      viewModel.setTool(tool);
      await tapText(tester, text, kind: kind);
      expect(viewModel.currentPage, 2, reason: '$tool $kind');
      expect(find.text('You came from page 1.'), findsOneWidget);
      await tap(tester, find.text('Go back'));
      expect(viewModel.currentPage, 0);
    }
    expect(viewModel.pages.first.strokes.value, isEmpty);

    // The lasso picks it instead, to open it from the bar or take it away.
    // With a pen, as fingers only scroll once one has been used.
    viewModel.setTool(EditorTool.lasso);
    await tapText(tester, text, kind: PointerDeviceKind.stylus);
    expect(viewModel.currentPage, 0);
    await tap(tester, find.byTooltip('Open link'));
    expect(viewModel.currentPage, 2);
    await tap(tester, find.text('Go back'));
    await tapText(tester, text);
    await tap(tester, find.byTooltip('Remove link'));
    expect(viewModel.selectedText!.link, isNull);
    expect(viewModel.selectedText!.content, 'Page 3');
    viewModel.undo();
    expect(viewModel.pages.first.texts.value.single.link?.pageId, third);
    await end(tester);
  });

  testWidgetsWithDatabase('a link goes to another notebook, and back', (
    tester,
    db,
  ) async {
    final biology = await withPages(db, 'Biology', 1);
    final chemistry = await withPages(db, 'Chemistry', 3);
    await PageRepository(db).setBookmark(
      (await PageRepository(db).getPages(chemistry.id))[1].id,
      'Acids',
    );
    await open(tester, db, biology.id);
    await addLink(tester, 'Another notebook');
    await tap(tester, find.text('Chemistry'));
    expect(find.text('The whole notebook'), findsOneWidget);
    await tap(tester, find.text('Acids'));
    final text = editor(tester).selectedText!;
    expect(text.content, 'Chemistry: Acids');
    editor(tester).clearSelection();
    await settle(tester);

    await tapText(tester, text);
    await opens(tester, chemistry.id);
    expect(editor(tester).currentPage, 1);
    expect(find.text('You came from “Biology”.'), findsOneWidget);
    await tap(tester, find.text('Go back'));
    await opens(tester, biology.id);

    // Gone for now.
    await whileAppRuns(
      tester,
      () => NotebookRepository(db).moveToBin(chemistry.id),
    );
    await tapText(tester, text);
    expect(editor(tester).notebookId, biology.id);
    expect(
      find.text("What this link led to isn't here any more."),
      findsOneWidget,
    );
    await end(tester);
  });
}
