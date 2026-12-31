import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/phone_region.dart';
import 'package:lockin_z/data/services/phone_voice.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/font_repository.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_file_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/page_clip_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/photo_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/data/services/web_images.dart';
import 'package:lockin_z/ui/browser/view_models/browser_view_model.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/editor_menu.dart';
import 'package:lockin_z/ui/editor/widgets/editor_screen.dart';
import 'package:lockin_z/ui/editor/widgets/named_button.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'fonts.dart';
import 'handwriting.dart';
import 'images.dart';
import 'notebook_file.dart';
import 'pdf.dart';
import 'photos.dart';
import 'recording.dart';
import 'web.dart';
import 'reminders.dart';
import 'study.dart';
import 'voice.dart';

/// Opens the notebook [notebookId] in the editor, on a screen of [size].
Future<void> pumpEditor(
  WidgetTester tester,
  AppDatabase db,
  String notebookId, {
  Size size = const Size(412, 915),
  double pixelRatio = 1,
  FakePdfReader? pdfReader,
  MemoryPdfStore? pdfStore,
  FakeRecordingParts? recordingParts,
  FakeDroppedImages? droppedImages,
  FakePhoneClipboard? phoneClipboard,
  MemoryImageStore? stickerStore,
  FontRepository? fonts,
  FakeHandwritingReader? handwriting,
  FakeWebPages? webPages,
  WebImages? webImages,
  PlannerRepository? planner,
  ReminderRepository? reminders,
  PageClipRepository? clips,
  FakePhotoPicker? photoPicker,
  FakePhotoStraightener? straightener,
  FakeScannedPdf? scannedPdf,
  FakeVoice? voice,
  PhoneRegion? phoneRegion,
  FakeNotebookArchive? archive,
  int? initialPage,
  String find = '',
}) async {
  tester.view
    ..physicalSize = size * pixelRatio
    ..devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  final stickers = StickerRepository(
    db,
    stickerStore ?? MemoryImageStore(),
    decoder: FakePictureDecoder(),
  );
  final keptFonts = fonts ?? fakeFonts();
  final imageRepository = ImageRepository(
    db,
    MemoryImageStore(),
    decoder: FakePictureDecoder(),
    droppedImages: droppedImages,
    phoneClipboard: phoneClipboard,
    webImages: webImages,
  );
  final photos = PhotoRepository(
    SettingsRepository(db),
    picker: photoPicker ?? FakePhotoPicker(),
    decoder: FakePictureDecoder(),
    straightener: straightener ?? FakePhotoStraightener(),
  );
  // As the app does when it starts.
  await photos.notebookOfLostPhoto();
  final copied = clips ?? PageClipRepository(phoneClipboard: phoneClipboard);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider.value(value: photos),
        Provider.value(value: stickers),
        Provider.value(value: keptFonts),
        Provider(create: (_) => SettingsRepository(db)),
        Provider(create: (_) => ReminderRepository(FakeReminders())),
        Provider(
          create: (_) => HandwritingRepository(
            reader: handwriting ?? FakeHandwritingReader(),
          ),
        ),
        if (voice != null) ...[
          Provider<PhoneVoice>.value(value: voice),
          Provider(
            create: (_) => NotebookTextRepository(
              pageRepository: PageRepository(db),
              pdfRepository: PdfRepository(
                db,
                MemoryPdfStore(),
                reader: pdfReader ?? FakePdfReader(),
              ),
              handwritingRepository: HandwritingRepository(
                reader: handwriting ?? FakeHandwritingReader(),
              ),
              settingsRepository: SettingsRepository(db),
            ),
          ),
        ],
        Provider(
          create: (_) => scannedPdf != null
              ? searchRepository(db, scannedPdf)
              : SearchRepository(
                  db,
                  notebookRepository: NotebookRepository(db),
                  pageRepository: PageRepository(db),
                  notebookTextRepository: NotebookTextRepository(
                    pageRepository: PageRepository(db),
                    pdfRepository: PdfRepository(
                      db,
                      MemoryPdfStore(),
                      reader: pdfReader ?? FakePdfReader(),
                    ),
                    handwritingRepository: HandwritingRepository(
                      reader: handwriting ?? FakeHandwritingReader(),
                    ),
                    settingsRepository: SettingsRepository(db),
                  ),
                ),
        ),
      ],
      child: MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => BrowserViewModel(
                settingsRepository: SettingsRepository(db),
                imageRepository: imageRepository,
                newPage: (webPages ?? FakeWebPages()).call,
              ),
            ),
          ],
          child: ChangeNotifierProvider(
            create: (_) => EditorViewModel(
              notebookRepository: NotebookRepository(db),
              pageRepository: PageRepository(db),
              pdfRepository: PdfRepository(
                db,
                pdfStore ?? scannedPdf?.store ?? MemoryPdfStore(),
                reader: pdfReader ?? scannedPdf?.reader ?? FakePdfReader(),
                writer: FakePdfWriter(),
              ),
              recordingRepository: (recordingParts ?? FakeRecordingParts())
                  .repository(db),
              imageRepository: imageRepository,
              photoRepository: photos,
              clipRepository: copied,
              stickerRepository: stickers,
              fontRepository: keptFonts,
              handwritingRepository: HandwritingRepository(
                reader: handwriting ?? FakeHandwritingReader(),
              ),
              settingsRepository: SettingsRepository(db),
              plannerRepository: planner,
              reminderRepository: reminders,
              designRepository: PageDesignRepository(db),
              phoneRegion: phoneRegion,
              notebookFileRepository: NotebookFileRepository(
                db,
                pdfStore ?? scannedPdf?.store ?? MemoryPdfStore(),
                MemoryRecordingStore(),
                imageStore: MemoryImageStore(),
                fontStore: MemoryFontStore(),
                archive: archive ?? FakeNotebookArchive(),
              ),
              notebookId: notebookId,
            ),
            child: EditorScreen(initialPage: initialPage, find: find),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Where the notebook's screen has [text], other than as the name under an
/// icon of its bars.
Finder textBesideNames(String text) => find.byElementPredicate(
  (element) =>
      element.widget is Text &&
      (element.widget as Text).data == text &&
      element.findAncestorWidgetOfExactType<NamedIcon>() == null,
  description: '"$text" that is not under an icon',
);

/// Taps [label] on the toolbar, slid into sight first: phones don't show all
/// of the tools at once.
Future<void> tapOnToolBar(WidgetTester tester, String label) async {
  final button = find.byTooltip(label);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Opens the options of the tool [label]: a tap picks a tool, and a tap on
/// it once it's picked opens them.
Future<void> openToolOptions(WidgetTester tester, String label) async {
  await tapOnToolBar(tester, label);
  if (find.byType(ToolOptionsPanel).evaluate().isEmpty) {
    await tapOnToolBar(tester, label);
  }
  expect(find.byType(ToolOptionsPanel), findsOneWidget);
}

/// Opens what can go on the toolbar, or the page beside that, where it's
/// arranged.
Future<void> openToolBarSheet(
  WidgetTester tester, {
  bool arrange = false,
}) async {
  await tester.tap(find.byTooltip('Add tools'));
  await tester.pumpAndSettle();
  if (!arrange) return;
  await tester.tap(find.text('Arrange'));
  await tester.pumpAndSettle();
}

/// What of [what] is in the sheet that [openToolBarSheet] opened, and not on
/// the toolbar.
Finder inToolBarSheet(Finder what) =>
    find.descendant(of: find.byType(BottomSheet), matching: what);

/// Scrolls the sheet that [openToolBarSheet] opened to [what].
Future<void> showInToolBarSheet(WidgetTester tester, Finder what) async {
  final list = find.byType(Scrollable).last;
  tester.state<ScrollableState>(list).position.jumpTo(0);
  await tester.pump();
  await tester.scrollUntilVisible(inToolBarSheet(what), 100, scrollable: list);
  await tester.pumpAndSettle();
}

/// Taps [what] in the sheet that [openToolBarSheet] opened, wherever it is.
Future<void> tapInToolBarSheet(WidgetTester tester, Finder what) async {
  await showInToolBarSheet(tester, what);
  await tester.tap(inToolBarSheet(what));
  await tester.pumpAndSettle();
}

/// Closes the sheet that [openToolBarSheet] opened.
Future<void> closeToolBarSheet(WidgetTester tester) async {
  Navigator.of(tester.element(find.text('Arrange'))).pop();
  await tester.pumpAndSettle();
}

/// Opens the settings for writing and drawing.
Future<void> openDrawingSettings(WidgetTester tester) async {
  await openToolBarSheet(tester);
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
}

/// Taps the button of [tool] on the toolbar, which first gets one with + if it
/// has none.
Future<void> tapTool(WidgetTester tester, String tool) async {
  final button = find.byTooltip(tool);
  if (button.evaluate().isEmpty) {
    await openToolBarSheet(tester);
    await tapInToolBarSheet(tester, find.text(tool));
    await closeToolBarSheet(tester);
  }
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Opens the menu of a notebook that has [item]: that of the page number, or
/// ⋮ and the part of it where [item] is. [button] is the ⋮ of the notebook
/// meant, if there are two.
Future<void> openMenuWith(
  WidgetTester tester,
  String item, {
  Finder? button,
}) async {
  final part = [
    for (final each in EditorMenuItem.values)
      if (each.label == item) each.part,
  ].firstOrNull;
  if (part == EditorMenuPart.pages) {
    await tester.tap(find.byTooltip(part!.label));
    await tester.pumpAndSettle();
    return;
  }
  await tester.tap(button ?? find.byTooltip('More options'));
  await tester.pumpAndSettle();
  if (part == null) return;
  await tester.tap(find.text(part.label));
  await tester.pumpAndSettle();
}

/// Picks [item] in one of a notebook's menus, as [openMenuWith] opens it.
Future<void> pickInMenu(
  WidgetTester tester,
  String item, {
  Finder? button,
}) async {
  await openMenuWith(tester, item, button: button);
  // The pages under it may have a button called the same.
  final line = find.text(item).last;
  await tester.ensureVisible(line);
  await tester.pumpAndSettle();
  await tester.tap(line);
  await tester.pumpAndSettle();
}
