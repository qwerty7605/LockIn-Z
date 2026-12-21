import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/notebook_pdf.dart';

import '../../helpers/fonts.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  testWidgets('writes every page of a notebook, with its ink and text', (
    tester,
  ) async {
    final writer = FakePdfWriter();
    await tester.runAsync(() async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final pages = PageRepository(db);
      final page = (await pages.getPages(notebook.id)).single;
      final at = DateTime.utc(2026, 12, 18);
      await pages.applyChange(
        PageChange(
          addedStrokes: [
            Stroke(
              id: 'a',
              pageId: page.id,
              tool: StrokeTool.pen,
              color: 0xFF000000,
              width: 2,
              points: const [
                StrokePoint(x: 10, y: 10, pressure: 0.5, time: 0),
                StrokePoint(x: 90, y: 40, pressure: 0.5, time: 8),
              ],
              startedAt: at,
            ),
          ],
          addedTexts: [
            PageText(
              id: 'b',
              pageId: page.id,
              content: 'Mitosis',
              fontSize: 16,
              color: 0xFF000000,
              x: 20,
              y: 60,
              width: 120,
              height: 21,
              addedAt: at,
            ),
          ],
        ),
      );

      await NotebookPdf(
        pages,
        ImageRepository(db, MemoryImageStore()),
        fakeFonts(),
        PdfRepository(db, MemoryPdfStore(), writer: writer),
      ).write(notebook.id, title: 'Biology');
    });

    final written = writer.writes.single;
    expect(written.path, endsWith('Biology.pdf'));
    final page = written.pages.single;
    expect(page.ink, hasLength(1));
    expect(page.texts.length + page.images.length, 1);
  });
}
