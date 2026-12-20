import 'dart:typed_data';
import 'dart:ui';

import '../../data/repositories/font_repository.dart';
import '../../data/repositories/image_repository.dart';
import '../../data/repositories/page_repository.dart';
import '../../data/repositories/pdf_repository.dart';
import '../../domain/models/page_export.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_text.dart';
import '../../domain/models/stroke.dart';
import 'ink/pdf_shapes.dart';
import 'ink/text_export.dart';
import 'widgets/paper_ruling.dart';
import 'widgets/planner_print.dart';

/// Writes a notebook as a PDF, from what's saved, as the editor's "Export
/// as PDF" does with what it shows: such as for a copy in Google Drive that
/// can be read anywhere. Tape covers what's under it.
class NotebookPdf {
  const NotebookPdf(this._pages, this._images, this._fonts, this._pdfs);

  final PageRepository _pages;
  final ImageRepository _images;
  final FontRepository _fonts;
  final PdfRepository _pdfs;

  /// Writes notebook [notebookId], called [title], as a PDF in a folder the
  /// system may clear, and returns its path.
  Future<String> write(String notebookId, {required String title}) async {
    final exports = <PageExport>[];
    final fonts = <String?, Uint8List>{};
    final content = await _pages.getNotebookContent(notebookId);
    final files = await _images.filesOf({
      for (final page in content.values)
        for (final image in page.images) image.fileId,
    });
    for (final page in await _pages.getPages(notebookId)) {
      final onDark = page.pdf == null && isDarkPaper(page.paper.color);
      final onPage = content[page.id];
      final images = onPage?.images ?? const <PageImage>[];
      final texts = <TextExport>[];
      final drawnTexts = <ImageExport>[];
      final printed = switch (page.paper.template) {
        final template? => plannerPrint(
          template,
          Size(page.width, page.height),
        ).labels,
        null => const <PageText>[],
      };
      for (final text in [...printed, ...?onPage?.texts]) {
        final font = fonts[text.font] ??= await _fonts.bytesOf(text.font);
        if (textExport(text, font) case final export?) {
          texts.add(export);
        } else {
          drawnTexts.add(await drawText(text));
        }
      }
      exports.add(
        PageExport(
          width: page.width,
          height: page.height,
          pdf: page.pdf,
          paper: paperShapes(
            page.paper,
            Size(page.width, page.height),
            filled: page.pdf == null,
          ),
          images: [
            for (final image in images)
              if (files[image.fileId] case final file?)
                ImageExport(
                  path: file.path,
                  format: file.format,
                  x: image.x,
                  y: image.y,
                  width: image.width,
                  height: image.height,
                  crop: image.crop,
                  rotation: image.rotation,
                ),
            ...drawnTexts,
          ],
          texts: texts,
          ink: [
            for (final stroke in onPage?.strokes ?? const <Stroke>[])
              ...strokeShapes(stroke, onDark: onDark),
          ],
        ),
      );
    }
    return _pdfs.exportPdf(exports, title: title);
  }
}
