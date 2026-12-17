import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/font_repository.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/sticker_repository.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/editor_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'fonts.dart';
import 'handwriting.dart';
import 'images.dart';
import 'pdf.dart';
import 'recording.dart';

/// Opens the notebook [notebookId] in the editor, on a screen of [size].
Future<void> pumpEditor(
  WidgetTester tester,
  AppDatabase db,
  String notebookId, {
  Size size = const Size(412, 915),
  double pixelRatio = 1,
  FakePdfReader? pdfReader,
  FakeRecordingParts? recordingParts,
  FakeDroppedImages? droppedImages,
  FakeClipboardImages? clipboardImages,
  MemoryImageStore? stickerStore,
  FontRepository? fonts,
  FakeHandwritingReader? handwriting,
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
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider.value(value: stickers),
        Provider.value(value: keptFonts),
      ],
      child: MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => EditorViewModel(
            notebookRepository: NotebookRepository(db),
            pageRepository: PageRepository(db),
            pdfRepository: PdfRepository(
              db,
              MemoryPdfStore(),
              reader: pdfReader ?? FakePdfReader(),
              writer: FakePdfWriter(),
            ),
            recordingRepository: (recordingParts ?? FakeRecordingParts())
                .repository(db),
            imageRepository: ImageRepository(
              db,
              MemoryImageStore(),
              decoder: FakePictureDecoder(),
              droppedImages: droppedImages,
              clipboardImages: clipboardImages,
            ),
            stickerRepository: stickers,
            fontRepository: keptFonts,
            handwritingRepository: HandwritingRepository(
              reader: handwriting ?? FakeHandwritingReader(),
            ),
            settingsRepository: SettingsRepository(db),
            notebookId: notebookId,
          ),
          child: const EditorScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
