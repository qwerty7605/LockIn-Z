import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/files.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await readFiles(tester);
    await tester.pumpAndSettle();
  }

  EditorViewModel editor(WidgetTester tester) => tester
      .element(find.byType(PageCanvas, skipOffstage: false).first)
      .read<EditorViewModel>();

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await settle(tester);
  }

  /// Opens a new notebook on a phone.
  Future<EditorViewModel> start(WidgetTester tester, AppDatabase db) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpApp(tester, db);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(Routes.notebook(notebook.id));
    await settle(tester);
    return editor(tester);
  }

  testWidgetsWithDatabase('a sticky note is added, read, changed and deleted', (
    tester,
    db,
  ) async {
    final viewModel = await start(tester, db);
    await tap(tester, find.byTooltip('More options'));
    await tap(tester, find.text('Add a sticky note'));
    await tester.enterText(find.byType(TextField), 'Ask about the Krebs cycle');
    await tap(tester, find.text('Add'));

    final page = viewModel.pages.single;
    PageText note() => page.texts.value.single;
    expect(note().isNote, isTrue);
    expect(note().width, note().height);
    expect(note().width, lessThan(40));

    // A tap with the pen opens it, and draws nothing.
    viewModel
      ..clearSelection()
      ..setTool(EditorTool.pen);
    await tester.pumpAndSettle();
    final canvas = tester.getRect(find.byType(PageCanvas).first);
    final shown =
        canvas.topLeft + note().frame.center * (canvas.width / page.width);
    Future<void> tapNote() async {
      await tester.tapAt(shown, kind: PointerDeviceKind.stylus);
      await settle(tester);
    }

    await tapNote();
    expect(find.text('Ask about the Krebs cycle'), findsOneWidget);
    expect(page.strokes.value, isEmpty);
    await tester.enterText(find.byType(TextField), 'Asked');
    await tap(tester, find.text('Done'));
    expect(note().content, 'Asked');
    final saved = await whileAppRuns(tester, () async {
      await viewModel.saved;
      return PageRepository(db).getTexts(page.pageId);
    });
    expect(saved.single.isNote, isTrue);
    expect(saved.single.content, 'Asked');

    await tapNote();
    await tap(tester, find.text('Delete note'));
    expect(page.texts.value, isEmpty);
    viewModel.undo();
    expect(note().content, 'Asked');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
