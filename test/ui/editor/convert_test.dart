import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/fonts.dart';
import '../../helpers/handwriting.dart';

void main() {
  /// Opens a notebook, writes a stroke and selects it.
  Future<EditorViewModel> pumpWritten(
    WidgetTester tester,
    AppDatabase db, {
    FakeHandwritingReader? handwriting,
    FakeGoogleFonts? google,
  }) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(
      tester,
      db,
      notebook.id,
      handwriting: handwriting,
      fonts: fakeFonts(google: google),
    );
    await tester.dragFrom(const Offset(150, 400), const Offset(80, 40));
    await tapOnToolBar(tester, 'Lasso');
    final lasso = await tester.startGesture(const Offset(100, 350));
    for (final at in const [
      Offset(300, 350),
      Offset(300, 500),
      Offset(100, 500),
    ]) {
      await lasso.moveTo(at);
    }
    await lasso.up();
    await tester.pumpAndSettle();
    return tester
        .element(find.byTooltip('Convert to text'))
        .read<EditorViewModel>();
  }

  testWidgetsWithDatabase('handwriting becomes text, once corrected', (
    tester,
    db,
  ) async {
    final viewModel = await pumpWritten(
      tester,
      db,
      handwriting: FakeHandwritingReader()..answers.add('Mitosls'),
    );

    await tester.tap(find.byTooltip('Convert to text'));
    await tester.pumpAndSettle();
    expect(find.text('Mitosls'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Mitosis');
    await tester.pump();
    await tester.tap(find.text('Replace writing'));
    await tester.pumpAndSettle();

    expect(viewModel.selectedText?.content, 'Mitosis');
    expect(viewModel.pages.single.allStrokes, isEmpty);

    await tester.tap(find.byTooltip('Edit text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Meiosis');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(viewModel.selectedText?.content, 'Meiosis');
    final size = viewModel.selectedText!.fontSize;
    await tester.tap(find.byTooltip('Larger text'));
    expect(viewModel.selectedText!.fontSize, greaterThan(size));
    await viewModel.saved;
  });

  testWidgetsWithDatabase('a new language is downloaded first, and can be '
      'tried again', (tester, db) async {
    await SettingsRepository(db)
        .setTextPreferences(const TextPreferences(language: 'fil-Latn'));
    final handwriting = FakeHandwritingReader()
      ..error = Exception('offline')
      ..answers.add('Magandang araw');
    await pumpWritten(tester, db, handwriting: handwriting);

    await tester.tap(find.byTooltip('Convert to text'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download Filipino'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isException);
    expect(find.textContaining("Couldn't download Filipino"), findsOneWidget);

    await tester.tap(find.text('Download Filipino'));
    await tester.pumpAndSettle();
    expect(find.text('Magandang araw'), findsOneWidget);
  });

  final alert = find.text('Download a language first');
  final chip = find.widgetWithText(FilterChip, 'Handwriting to text');

  /// Opens a notebook and its pen's options, and taps "Handwriting to text".
  Future<EditorViewModel> turnOnText(
    WidgetTester tester,
    AppDatabase db,
    FakeHandwritingReader handwriting,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, handwriting: handwriting);
    await tester.tap(find.byTooltip('Pen'));
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    return tester.element(find.byTooltip('Pen')).read<EditorViewModel>();
  }

  bool isOn(WidgetTester tester) => tester.widget<FilterChip>(chip).selected;

  /// Closes the pen's options, to write where they are.
  Future<void> closeOptions(WidgetTester tester) async {
    if (find.byType(ToolOptionsPanel).evaluate().isEmpty) return;
    await tester.tap(find.byTooltip('Pen'));
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('writing can turn into text by itself', (
    tester,
    db,
  ) async {
    final handwriting = FakeHandwritingReader()
      ..ready.clear()
      ..answers.add('Mitosis');
    final viewModel = await turnOnText(tester, db, handwriting);
    // Its language isn't here yet, which is said at once. Until it is, it's
    // off.
    expect(alert, findsOneWidget);
    expect(find.textContaining('To turn your writing into text'), findsOne);
    expect(isOn(tester), isFalse);
    await tester.tap(find.widgetWithText(FilledButton, 'Download'));
    await tester.pumpAndSettle();
    expect(alert, findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(isOn(tester), isTrue);
    expect(find.text('T'), findsNWidgets(3));
    expect(find.bySemanticsLabel('T'), findsNothing);
    await closeOptions(tester);
    await tester.dragFrom(const Offset(150, 400), const Offset(80, 40));
    await tester.pump(TextPreferences.defaultPause);
    await tester.pumpAndSettle();

    expect(viewModel.pages.single.texts.value.single.content, 'Mitosis');
    await viewModel.saved;
  });

  testWidgetsWithDatabase('it stays off for who closes that, or has no '
      'internet', (tester, db) async {
    final handwriting = FakeHandwritingReader()
      ..ready.clear()
      ..error = Exception('offline');
    final viewModel = await turnOnText(tester, db, handwriting);
    await tester.tap(find.widgetWithText(FilledButton, 'Download'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isException);
    expect(find.textContaining("Couldn't download English"), findsOneWidget);
    expect(viewModel.textPreferences.auto, isFalse);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(alert, findsNothing);
    expect(isOn(tester), isFalse);

    // Each time it's tapped it's asked again.
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(alert, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(isOn(tester), isFalse);

    // What's written stays as it is, and nothing pops up later.
    await closeOptions(tester);
    await tester.dragFrom(const Offset(150, 400), const Offset(80, 40));
    await tester.pump(TextPreferences.defaultPause);
    await tester.pumpAndSettle();
    expect(viewModel.pages.single.allStrokes, hasLength(1));
    expect(viewModel.pages.single.texts.value, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    await viewModel.saved;
  });

  testWidgetsWithDatabase('with its language here it goes on without a '
      'question, and off', (tester, db) async {
    final viewModel = await turnOnText(tester, db, FakeHandwritingReader());
    expect(alert, findsNothing);
    expect(isOn(tester), isTrue);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(isOn(tester), isFalse);
    await viewModel.saved;
  });

  testWidgetsWithDatabase('tapping it twice asks once, and not at all once '
      'the notebook is left', (tester, db) async {
    final answer = Completer<void>();
    final handwriting = FakeHandwritingReader()
      ..ready.clear()
      ..wait = answer.future;
    final viewModel = await turnOnText(tester, db, handwriting);
    await tester.tap(chip);
    await tester.pump();
    expect(handwriting.asked, 1);
    await viewModel.saved;
    await tester.pumpWidget(const SizedBox());
    answer.complete();
    await tester.pumpAndSettle();
    expect(alert, findsNothing);
  });

  testWidgetsWithDatabase('a notebook that opens with it on but without the '
      'language says so at once', (tester, db) async {
    await SettingsRepository(db)
        .setTextPreferences(const TextPreferences(language: 'de', auto: true));
    final handwriting = FakeHandwritingReader()..answers.add('Zelle');
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, handwriting: handwriting);
    await tester.pumpAndSettle();
    final viewModel = tester
        .element(find.byTooltip('Pen'))
        .read<EditorViewModel>();
    expect(
      find.text('Handwriting to text is off until you download German.'),
      findsOneWidget,
    );
    expect(viewModel.textPreferences.auto, isFalse);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Download'));
    await tester.pumpAndSettle();
    expect(alert, findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Download'));
    await tester.pumpAndSettle();
    expect(handwriting.ready, {'en', 'de'});
    expect(viewModel.textPreferences.auto, isTrue);
    expect(find.byType(SnackBar), findsNothing);

    await tester.dragFrom(const Offset(150, 400), const Offset(80, 40));
    await tester.pump(TextPreferences.defaultPause);
    await tester.pumpAndSettle();
    expect(viewModel.pages.single.texts.value.single.content, 'Zelle');
    expect(handwriting.languages, {'de'});
    await viewModel.saved;
  });

  testWidgetsWithDatabase('the text tool types text on the page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    await tapOnToolBar(tester, 'Text');
    await tester.tapAt(const Offset(150, 400));
    await tester.pumpAndSettle();
    expect(find.text('Add text'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Photosynthesis');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    final viewModel = tester
        .element(find.byTooltip('Text'))
        .read<EditorViewModel>();
    expect(viewModel.selectedText?.content, 'Photosynthesis');

    // Emptying it deletes it.
    await tester.tap(find.byTooltip('Edit text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(viewModel.pages.single.texts.value, isEmpty);
    await viewModel.saved;
  });

  testWidgetsWithDatabase('a font can be picked by downloading it', (
    tester,
    db,
  ) async {
    final google = FakeGoogleFonts()..missing.add('Nope');
    final viewModel = await pumpWritten(tester, db, google: google);
    viewModel.convertHandwriting('Mitosis');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Font'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Nope');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get "Nope" from Google Fonts'));
    await tester.pumpAndSettle();
    expect(find.textContaining('has no font called "Nope"'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'patrick');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Patrick Hand'));
    await tester.pumpAndSettle();

    expect(google.downloads, ['Patrick Hand']);
    expect(viewModel.selectedText?.font, 'google:Patrick Hand');
    expect(viewModel.textPreferences.font, 'google:Patrick Hand');
    await viewModel.saved;
  });
}
