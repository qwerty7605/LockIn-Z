import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/flashcard_reminder_repository.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/pdf_scan_words_repository.dart';
import 'package:lockin_z/data/repositories/picture_words_repository.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/study_repository.dart';
import 'package:lockin_z/data/services/device_permissions.dart';
import 'package:lockin_z/data/services/open_ai.dart';
import 'package:lockin_z/data/services/phone_voice.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:lockin_z/ui/study/view_models/study_view_model.dart';
import 'package:lockin_z/ui/study/widgets/study_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'handwriting.dart';
import 'images.dart';
import 'pdf.dart';
import 'photos.dart';
import 'reminders.dart';
import 'voice.dart';

/// A PDF whose pages are only pictures, in which the phone reads [lines].
class FakeScannedPdf {
  FakeScannedPdf(this._db, List<List<String>> lines, {List<Size>? sizes})
    : reader = FakePdfReader(
        sizes ?? List.filled(lines.length, const Size(612, 792)),
      ) {
    for (final (index, words) in lines.indexed) {
      scanner.lines[FakeTextScanner.pagePath(index)] = [
        for (final (row, line) in words.indexed)
          ScannedLine.box(line, 10, 20.0 * row, 190, 20.0 * row + 16),
      ];
    }
  }

  final AppDatabase _db;
  final FakePdfReader reader;
  final scanner = FakeTextScanner();
  final store = MemoryPdfStore();

  late final pdfs = PdfRepository(_db, store, reader: reader);

  /// Reads the pages. A new one is as after starting the app again.
  PdfScanWordsRepository newRepository() =>
      PdfScanWordsRepository(_db, pdfRepository: pdfs, scanner: scanner);

  /// Makes a notebook of it.
  Future<Notebook> import() =>
      pdfs.importPdf('/handout.pdf', fileName: 'Handout.pdf');
}

/// Searches the notebooks of [db], and reads the scanned pages of [pdf]. A new
/// one is as after starting the app again.
SearchRepository searchRepository(AppDatabase db, FakeScannedPdf pdf) =>
    SearchRepository(
      db,
      notebookRepository: NotebookRepository(db),
      pageRepository: PageRepository(db),
      notebookTextRepository: NotebookTextRepository(
        pageRepository: PageRepository(db),
        pdfRepository: pdf.pdfs,
        handwritingRepository: HandwritingRepository(
          reader: FakeHandwritingReader(),
        ),
        settingsRepository: SettingsRepository(db),
      ),
      pdfScanWordsRepository: pdf.newRepository(),
    );

/// The study tools of [db], asking [openAi]. They get the words in pictures
/// from [pictureWords], and those of PDFs from [scannedPdf].
StudyRepository studyRepository(
  AppDatabase db, {
  required OpenAi openAi,
  PictureWordsRepository? pictureWords,
  FakeScannedPdf? scannedPdf,
  PlanRepository? plans,
  FakeHandwritingReader? handwriting,
  DateTime Function()? clock,
}) => StudyRepository(
  db,
  aiRepository: AiRepository(
    SettingsRepository(db),
    openAi: openAi,
    plans: plans,
  ),
  notebookTextRepository: NotebookTextRepository(
    pageRepository: PageRepository(db),
    pdfRepository:
        scannedPdf?.pdfs ??
        PdfRepository(db, MemoryPdfStore(), reader: FakePdfReader()),
    handwritingRepository: HandwritingRepository(
      reader: handwriting ?? FakeHandwritingReader(),
    ),
    settingsRepository: SettingsRepository(db),
    pictureWordsRepository: pictureWords,
    pdfScanWordsRepository: scannedPdf?.newRepository(),
  ),
  clock: clock,
);

/// Puts a photo on the first page of notebook [notebookId], [y] from its
/// top, in which the phone reads [words]. Returns what reads it, and the
/// photo.
Future<(PictureWordsRepository, Uint8List)> placePhoto(
  AppDatabase db,
  String notebookId,
  List<String> words, {
  double y = 0,
}) async {
  final pages = PageRepository(db);
  final images = ImageRepository(
    db,
    MemoryImageStore(),
    decoder: FakePictureDecoder(),
  );
  final photo = fakeImage(200, 100);
  final file = await images.importBytes(notebookId, photo, name: 'Photo.png');
  await pages.applyChange(
    PageChange(
      addedImages: [
        PageImage(
          id: 'photo at $y',
          pageId: (await pages.getPages(notebookId)).first.id,
          fileId: file.id,
          x: 0,
          y: y,
          width: 200,
          height: 100,
          addedAt: DateTime.utc(2026, 12, 26),
        ),
      ],
    ),
  );
  final scanner = FakeTextScanner();
  scanner.lines['/images/${file.id}.png'] = [
    for (final (index, line) in words.indexed)
      ScannedLine.box(line, 10, 10.0 * index, 190, 10.0 * index + 8),
  ];
  final reader = PictureWordsRepository(
    db,
    imageRepository: images,
    scanner: scanner,
  );
  return (reader, photo);
}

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

/// Opens [notebookId]'s study screen, on a phone-sized screen.
Future<void> pumpStudy(
  WidgetTester tester,
  AppDatabase db,
  String notebookId, {
  required OpenAi openAi,
  PictureWordsRepository? pictureWords,
  FakeScannedPdf? scannedPdf,
  PlanRepository? plans,
  FakeVoice? voice,
  FakeHandwritingReader? handwriting,
  bool showsCosts = false,
}) async {
  final planRepository = plans ?? PlanRepository(SettingsRepository(db));
  if (plans == null) addTearDown(planRepository.dispose);
  tester.view
    ..physicalSize = const Size(412, 915)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final study = studyRepository(
    db,
    openAi: openAi,
    pictureWords: pictureWords,
    scannedPdf: scannedPdf,
    plans: planRepository,
    handwriting: handwriting,
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ...flashcardReminderProviders(db, study),
        Provider(
          create: (_) => HandwritingRepository(
            reader: handwriting ?? FakeHandwritingReader(),
          ),
        ),
        if (voice != null) Provider<PhoneVoice>.value(value: voice),
      ],
      child: MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => StudyViewModel(
            studyRepository: study,
            aiRepository: AiRepository(
              SettingsRepository(db),
              openAi: openAi,
              plans: planRepository,
              showsCosts: showsCosts,
            ),
            planRepository: planRepository,
            settingsRepository: SettingsRepository(db),
            notebookRepository: NotebookRepository(db),
            notebookId: notebookId,
          ),
          child: const StudyScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// What the reminder of due flashcards needs, setting it on [reminders].
List<SingleChildWidget> flashcardReminderProviders(
  AppDatabase db,
  StudyRepository study, {
  FakeReminders? reminders,
  DevicePermissions permissions = const DevicePermissions(),
}) => [
  Provider<StudyRepository>.value(value: study),
  Provider<SettingsRepository>(create: (_) => SettingsRepository(db)),
  Provider<ReminderRepository>(
    create: (_) => ReminderRepository(
      reminders ?? FakeReminders(),
      permissions: permissions,
    ),
  ),
  Provider<FlashcardReminderRepository>(
    lazy: false,
    create: (context) =>
        FlashcardReminderRepository(study, context.read(), context.read())
          ..startSyncing(),
    dispose: (_, reminder) => reminder.dispose(),
  ),
];
