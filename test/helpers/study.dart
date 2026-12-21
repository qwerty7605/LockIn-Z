import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/study_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/ui/study/view_models/study_view_model.dart';
import 'package:lockin_z/ui/study/widgets/study_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'ai.dart';
import 'handwriting.dart';
import 'pdf.dart';

/// The study tools of [db], asking [openAi].
StudyRepository studyRepository(
  AppDatabase db, {
  required FakeOpenAi openAi,
  DateTime Function()? clock,
}) => StudyRepository(
  db,
  aiRepository: AiRepository(SettingsRepository(db), openAi: openAi),
  notebookTextRepository: NotebookTextRepository(
    pageRepository: PageRepository(db),
    pdfRepository: PdfRepository(db, MemoryPdfStore(), reader: FakePdfReader()),
    handwritingRepository: HandwritingRepository(
      reader: FakeHandwritingReader(),
    ),
    settingsRepository: SettingsRepository(db),
  ),
  clock: clock,
);

/// A notebook named [title] whose first page has [notes] typed on it.
Future<Notebook> notebookWith(
  AppDatabase db,
  String notes, {
  String title = 'Biology',
}) async {
  final notebook = await NotebookRepository(db).createNotebook(title);
  final pages = PageRepository(db);
  final page = (await pages.getPages(notebook.id)).single;
  await pages.applyChange(
    PageChange(
      addedTexts: [
        PageText(
          id: 'notes',
          pageId: page.id,
          content: notes,
          fontSize: 12,
          color: 0xFF000000,
          x: 40,
          y: 40,
          width: 300,
          height: 40,
          addedAt: DateTime.utc(2026, 12, 19),
        ),
      ],
    ),
  );
  return notebook;
}

/// A notebook with a page for each of [notes], with its words typed on it.
Future<Notebook> notebookWithPages(AppDatabase db, List<String> notes) async {
  final notebook = await notebookWith(db, notes.first);
  final pages = PageRepository(db);
  for (final (index, words) in notes.indexed.skip(1)) {
    await pages.insertPage(
      NotebookPage(id: 'page $index', notebookId: notebook.id, position: index),
    );
    await pages.applyChange(
      PageChange(
        addedTexts: [
          PageText(
            id: 'notes $index',
            pageId: 'page $index',
            content: words,
            fontSize: 12,
            color: 0xFF000000,
            x: 40,
            y: 40,
            width: 300,
            height: 40,
            addedAt: DateTime.utc(2026, 12, 19),
          ),
        ],
      ),
    );
  }
  return notebook;
}

/// Opens [notebookId]'s study screen, on a phone-sized screen, with the
/// study tools opened by a code unless [locked].
Future<void> pumpStudy(
  WidgetTester tester,
  AppDatabase db,
  String notebookId, {
  required FakeOpenAi openAi,
  bool locked = false,
}) async {
  if (!locked) await SettingsRepository(db).setStudyCode(testStudyCode);
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider(
        create: (_) => StudyViewModel(
          studyRepository: studyRepository(db, openAi: openAi),
          aiRepository: AiRepository(SettingsRepository(db), openAi: openAi),
          settingsRepository: SettingsRepository(db),
          notebookRepository: NotebookRepository(db),
          notebookId: notebookId,
        ),
        child: const StudyScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
