import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/routing/routes.dart';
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

  /// Waits for [done] while the app goes on.
  Future<void> wait(WidgetTester tester, bool Function() done) =>
      whileAppRuns(tester, () async {
        while (!done()) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      });

  const heading = TextLook(lines: [LineLook(size: LineSize.heading)]);

  testWidgetsWithDatabase('a contents page lists bookmarks and headings, and '
      'is made anew in its place', (tester, db) async {
    final viewModel = await start(tester, db);
    Future<void> makeContents() async {
      await tap(tester, find.byTooltip('More options'));
      await tap(tester, find.text('Contents page'));
    }

    await makeContents();
    await wait(
      tester,
      () => find.textContaining('Nothing to list yet').evaluate().isNotEmpty,
    );
    expect(find.textContaining('Nothing to list yet'), findsOneWidget);
    expect(viewModel.pages, hasLength(1));

    viewModel
      ..addTypedText(
        viewModel.pages.first,
        const Offset(50, 100),
        'Cells',
        look: heading,
      )
      ..addPage()
      ..setBookmark(1, 'Exam ${'very ' * 15}soon');
    await makeContents();
    await wait(tester, () => viewModel.pages.length == 3);
    await settle(tester);

    expect(viewModel.pages, hasLength(3));
    final contents = viewModel.pages.first;
    List<String> said() => [
      for (final text in contents.texts.value) text.content,
    ];
    expect(said().take(4), ['Contents', 'Cells', '2', isNotEmpty]);
    expect(said()[3], allOf(startsWith('Exam very'), endsWith('…')));
    expect(said()[4], '3');
    for (final text in contents.texts.value) {
      expect(text.x + text.width, lessThan(contents.width));
    }
    expect(contents.texts.value[1].link!.pageId, viewModel.pages[1].pageId);

    // The user's own words on it stay.
    viewModel
      ..addTypedText(contents, const Offset(50, 700), 'Mine')
      ..setBookmark(2, null)
      ..movePage(1, 2);
    await makeContents();
    await wait(tester, () => said().last == '3');
    await settle(tester);
    expect(viewModel.pages, hasLength(3));
    expect(said(), ['Mine', 'Contents', 'Cells', '3']);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('typed words are replaced on every page at once', (
    tester,
    db,
  ) async {
    // No language of handwriting is on the phone.
    const models = MethodChannel('google_mlkit_digital_ink_recognizer');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      models,
      (_) async => false,
    );
    final viewModel = await start(tester, db);
    viewModel
      ..addTypedText(viewModel.pages.first, const Offset(50, 100), 'A cell')
      ..addPage()
      ..addTypedText(viewModel.pages.last, const Offset(50, 100), 'Cells');
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('More options'));
    await tap(tester, find.text('Find in notebook'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), 'cell');
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('Replace'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Replace with'),
      'neuron',
    );
    await tap(tester, find.text('Replace all'));

    List<String> said() => [
      for (final page in viewModel.pages)
        for (final text in page.texts.value) text.content,
    ];
    await wait(tester, () => said().last == 'neurons');
    await settle(tester);
    expect(said(), ['A neuron', 'neurons']);
    expect(find.text('Replaced in 2 places on 2 pages.'), findsOneWidget);

    await tap(tester, find.text('Undo'));
    expect(said(), ['A cell', 'Cells']);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
