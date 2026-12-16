import 'dart:ui' show Size;

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_page.dart';
import '../../domain/models/page_export.dart';
import '../database/app_database.dart';
import '../services/pdf_reader.dart';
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
            sizes = await _reader.pageSizes(copy);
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

  /// Where the kept copy of the PDF with [fileId] is.
  Future<String> pathOf(String fileId) => _store.pathOf(fileId);

  /// Opens the kept copy of the PDF with [fileId] to draw its pages. Close
  /// it when done.
  Future<OpenPdf> open(String fileId) async =>
      _reader.open(await _store.pathOf(fileId));

  /// Writes [pages] as a PDF named after [title], in a folder the system
  /// may clear, and returns its path. Pages from PDFs are copied as they
  /// are, so their text stays selectable.
  Future<String> exportPdf(
    List<PageExport> pages, {
    required String title,
  }) async {
    final pdfPaths = <String, String>{};
    for (final page in pages) {
      if (page.pdf case final ref?) {
        pdfPaths[ref.fileId] ??= await _store.pathOf(ref.fileId);
      }
    }
    final path = await _store.newExportPath(exportFileName(title));
    await _writer.write(pages, pdfPaths: pdfPaths, path: path);
    return path;
  }

  /// [title] as a file name: characters some systems don't allow in names
  /// become dashes.
  static String exportFileName(String title) {
    var name = title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-').trim();
    // Leading dots hide files on some systems.
    name = name.replaceFirst(RegExp(r'^\.+'), '').trim();
    if (name.length > 100) name = name.substring(0, 100).trim();
    return '${name.isEmpty ? Notebook.defaultTitle : name}.pdf';
  }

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
          for (final (index, size) in sizes.indexed)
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
