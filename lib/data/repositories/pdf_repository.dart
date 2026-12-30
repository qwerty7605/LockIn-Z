import 'dart:math' show max;
import 'dart:ui' show Rect, Size;

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_page.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/page_export.dart';
import '../database/app_database.dart';
import '../services/file_names.dart';
import '../services/pdf_reader.dart';
import '../services/pdf_readings.dart';
import '../services/pdf_store.dart';
import '../services/pdf_writer.dart';

/// Thrown when a file can't be imported because it isn't a PDF the app can
/// read: it's damaged, empty, or needs a password.
class PdfImportException implements Exception {
  const PdfImportException(this.cause);

  final Object? cause;

  @override
  String toString() => 'PdfImportException: $cause';
}

/// Thrown when a PDF is left out, as the app closed while it read it. See
/// [PdfRepository.showAgain].
class PdfLeftOutException implements Exception {
  const PdfLeftOutException();

  @override
  String toString() => 'PdfLeftOutException';
}

/// Imports PDFs as notebooks and keeps the app's copies of them.
class PdfRepository {
  PdfRepository(
    this._db,
    this._store, {
    this._reader = const PdfReader(),
    this._writer = const PdfWriter(),
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final PdfStore _store;
  final PdfReader _reader;
  final PdfWriter _writer;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Imports and cleanups run one at a time, so a cleanup never deletes a
  /// copy whose import hasn't saved its records yet.
  Future<void> _busy = Future.value();

  /// Makes a notebook from the PDF at [path], named after [fileName], with
  /// one page per PDF page at the PDF page's size. Keeps a copy of the file.
  /// Throws [PdfImportException] if the file can't be read as a PDF.
  Future<Notebook> importPdf(String path, {required String fileName}) =>
      _oneAtATime(() async {
        final fileId = _uuid.v7();
        final copy = await _store.copyIn(fileId, path);
        try {
          final List<Size> sizes;
          try {
            sizes = await _store.readings.during(
              fileId,
              () => _reader.pageSizes(copy),
            );
          } catch (error) {
            throw PdfImportException(error);
          }
          if (sizes.isEmpty) throw const PdfImportException('No pages');
          return await _save(fileId, fileName, sizes);
        } catch (_) {
          await _store.delete(fileId);
          rethrow;
        }
      });

  /// The notebook made from the same PDF as the file at [path], the one
  /// edited last if there are more, and the PDF's ID; null if there's none.
  /// Those in Recently deleted don't count, nor those without a page of the
  /// PDF left.
  Future<({Notebook notebook, String fileId})?> notebookWith(
    String path,
  ) async {
    final kept = await _db.select(_db.pdfFiles).get();
    final same = await _store.sameAs(path, [for (final file in kept) file.id]);
    if (same.isEmpty) return null;
    final query =
        _db.select(_db.notebooks).join([
            innerJoin(
              _db.pages,
              _db.pages.notebookId.equalsExp(_db.notebooks.id) &
                  _db.pages.pdfFileId.isIn(same),
            ),
            leftOuterJoin(
              _db.binnedNotebooks,
              _db.binnedNotebooks.notebookId.equalsExp(_db.notebooks.id),
            ),
          ])
          ..where(_db.binnedNotebooks.notebookId.isNull())
          ..orderBy([OrderingTerm.desc(_db.notebooks.updatedAt)])
          ..limit(1);
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    final notebook = row.readTable(_db.notebooks);
    return (
      notebook: Notebook(
        id: notebook.id,
        title: notebook.title,
        createdAt: notebook.createdAt,
        updatedAt: notebook.updatedAt,
      ),
      fileId: row.readTable(_db.pages).pdfFileId!,
    );
  }

  /// Where the kept copy of the PDF with [fileId] is.
  Future<String> pathOf(String fileId) => _store.pathOf(fileId);

  /// The text of each page of the kept PDF with [fileId]; see
  /// [PdfReader.pageTexts]. Throws [PdfLeftOutException] if it's left out.
  Future<List<String>> pageTexts(String fileId) => _reading([
    fileId,
  ], () async => _reader.pageTexts(await _store.pathOf(fileId)));

  /// Opens the kept copy of the PDF with [fileId] to draw its pages. Close
  /// it when done. Throws [PdfLeftOutException] if it's left out.
  Future<OpenPdf> open(String fileId) async => _NotedPdf(
    await _reading([
      fileId,
    ], () async => _reader.open(await _store.pathOf(fileId))),
    <T>(read) => _store.readings.during(fileId, read),
  );

  /// Doesn't leave the PDF with [fileId] out any more, though the app
  /// closed while it read it. The next search reads its words again.
  Future<void> showAgain(String fileId) async {
    await _store.readings.allow(fileId);
    final pages = _db.selectOnly(_db.pages)
      ..addColumns([_db.pages.id])
      ..where(_db.pages.pdfFileId.equals(fileId));
    await (_db.delete(
      _db.pageWords,
    )..where((words) => words.pageId.isInQuery(pages))).go();
  }

  /// Notes whether the user is in the app; see [PdfReadings.inFront].
  set appInFront(bool value) => _store.readings.inFront = value;

  /// Does [read], which reads the kept PDFs with [fileIds]. Throws
  /// [PdfLeftOutException] if one is left out.
  Future<T> _reading<T>(
    Iterable<String> fileIds,
    Future<T> Function() read,
  ) async {
    for (final fileId in fileIds) {
      if (await _store.readings.isLeftOut(fileId)) {
        throw const PdfLeftOutException();
      }
    }
    var noted = read;
    for (final fileId in fileIds) {
      final inner = noted;
      noted = () => _store.readings.during(fileId, inner);
    }
    return noted();
  }

  /// Writes [pages] as a PDF named after [title], in a folder the system
  /// may clear, and returns its path. Pages from PDFs are copied as they
  /// are, so their text stays selectable. Throws [PdfLeftOutException] if
  /// one of those PDFs is left out.
  Future<String> exportPdf(List<PageExport> pages, {required String title}) =>
      _reading({
        for (final page in pages) ?page.pdf?.fileId,
      }, () => _writePdf(pages, exportFileName(title)));

  /// Writes [page], page [pageNumber] of notebook [title], as a PNG image
  /// named after them, such as `Biology page 3.png`, in a folder the
  /// system may clear, and returns its path. The image is drawn from the
  /// page as a PDF, so it looks just like the PDF export. Its longer side
  /// is [imageSize] pixels. Throws like [exportPdf].
  Future<String> exportPageImage(
    PageExport page, {
    required String title,
    required int pageNumber,
  }) => _reading([
    ?page.pdf?.fileId,
  ], () => _drawPageImage(page, title: title, pageNumber: pageNumber));

  Future<String> _drawPageImage(
    PageExport page, {
    required String title,
    required int pageNumber,
  }) async {
    final name =
        '${p.withoutExtension(exportFileName(title))} page $pageNumber';
    final pdf = await _reader.open(await _writePdf([page], '$name.pdf'));
    final Uint8List png;
    try {
      final drawn = pdf.pages.single;
      png = await drawn.drawPng(
        imageSize / max(drawn.size.width, drawn.size.height),
      );
    } finally {
      await pdf.close();
    }
    return _store.addExport('$name.png', png);
  }

  /// The longer side of page images, in pixels: sharp enough to zoom in on
  /// handwriting, at a few megabytes at most.
  static const imageSize = 2400;

  Future<String> _writePdf(List<PageExport> pages, String fileName) async {
    final pdfPaths = <String, String>{};
    for (final page in pages) {
      if (page.pdf case final ref?) {
        pdfPaths[ref.fileId] ??= await _store.pathOf(ref.fileId);
      }
    }
    final path = await _store.newExportPath(fileName);
    await _writer.write(pages, pdfPaths: pdfPaths, path: path);
    return path;
  }

  /// [title] as the name of a PDF file; see [fileNameFor].
  static String exportFileName(String title) => fileNameFor(title, 'pdf');

  /// Deletes kept PDFs that no notebook uses any more, such as those of
  /// deleted notebooks.
  Future<void> deleteUnusedFiles() => _oneAtATime(() async {
    final used = {
      for (final row in await _db.select(_db.pdfFiles).get()) row.id,
    };
    for (final fileId in await _store.fileIds()) {
      if (!used.contains(fileId)) await _store.delete(fileId);
    }
  });

  Future<Notebook> _save(
    String fileId,
    String fileName,
    List<Size> sizes,
  ) async {
    final now = _clock();
    final notebook = NotebookRow(
      id: _uuid.v7(),
      title: _titleFrom(fileName),
      createdAt: now,
      updatedAt: now,
    );
    await _db.transaction(() async {
      await _db.into(_db.notebooks).insert(notebook);
      await _db
          .into(_db.pdfFiles)
          .insert(
            PdfFileRow(
              id: fileId,
              notebookId: notebook.id,
              name: fileName,
              pageCount: sizes.length,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _db.batch(
        (batch) => batch.insertAll(_db.pages, [
          for (final (index, size)
              in sizes
                  .map((size) => safePageSize(size.width, size.height))
                  .indexed)
            PageRow(
              id: _uuid.v7(),
              notebookId: notebook.id,
              position: index,
              paper: PaperStyle.blank,
              width: size.width,
              height: size.height,
              pdfFileId: fileId,
              pdfPageIndex: index,
              createdAt: now,
              updatedAt: now,
            ),
        ]),
      );
    });
    return Notebook(
      id: notebook.id,
      title: notebook.title,
      createdAt: now,
      updatedAt: now,
    );
  }

  static String _titleFrom(String fileName) {
    final title = p.basenameWithoutExtension(fileName).trim();
    return title.isEmpty ? Notebook.defaultTitle : title;
  }

  Future<T> _oneAtATime<T>(Future<T> Function() task) {
    final result = _busy.then((_) => task());
    _busy = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

/// Notes that a PDF is being read while [_pdf] does.
class _NotedPdf implements OpenPdf {
  _NotedPdf(this._pdf, _During during)
    : pages = [for (final page in _pdf.pages) _NotedPage(page, during)];

  final OpenPdf _pdf;

  @override
  final List<OpenPdfPage> pages;

  @override
  Future<void> close() => _pdf.close();
}

/// Does what it's given, which reads a PDF.
typedef _During = Future<T> Function<T>(Future<T> Function() read);

class _NotedPage implements OpenPdfPage {
  _NotedPage(this._page, this._during);

  final OpenPdfPage _page;
  final _During _during;

  @override
  Size get size => _page.size;

  @override
  PdfDrawing draw(Rect area, double scale) {
    final drawing = _page.draw(area, scale);
    return PdfDrawing(
      area: drawing.area,
      scale: drawing.scale,
      image: _during(() => drawing.image),
      onCancel: drawing.cancel,
    );
  }

  @override
  Future<Uint8List> drawPng(double scale) =>
      _during(() => _page.drawPng(scale));

  @override
  Future<PagePixels?> drawPixels(
    Rect area,
    double scale, {
    int quarterTurns = 0,
  }) =>
      _during(() => _page.drawPixels(area, scale, quarterTurns: quarterTurns));

  @override
  Future<double> pictureShare() => _during(_page.pictureShare);

  @override
  Future<List<Rect>> letterBoxes() => _during(_page.letterBoxes);

  @override
  Future<PdfPageWords?> words() => _during(_page.words);

  @override
  Future<List<PdfPageLink>> links() => _during(_page.links);
}
