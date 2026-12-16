import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;

import 'package:ffi/ffi.dart';
import 'package:pdfium_dart/pdfium_dart.dart' as pdfium;
import 'package:pdfrx/pdfrx.dart';

import '../../domain/models/page_export.dart';

/// Thrown when a PDF can't be written.
class PdfWriteException implements Exception {
  const PdfWriteException(this.message);

  final String message;

  @override
  String toString() => 'PdfWriteException: $message';
}

/// Writes PDFs with PDFium.
class PdfWriter {
  const PdfWriter();

  /// Writes [pages] as a PDF at [path]. Pages from PDFs are copied from the
  /// files at [pdfPaths], by file ID, so their text stays text.
  Future<void> write(
    List<PageExport> pages, {
    required Map<String, String> pdfPaths,
    required String path,
  }) async {
    await pdfrxFlutterInitialize();
    await PdfrxEntryFunctions.instance.init();
    // PDFium can only do one thing at a time, so this runs on the isolate
    // where pdfrx uses it, between pdfrx's own calls.
    try {
      await PdfrxEntryFunctions.instance.compute(_writePdf, (
        pages: pages,
        pdfPaths: pdfPaths,
        path: path,
      ));
    } on Exception catch (error) {
      // pdfrx wraps what fails on its isolate in its own exception.
      throw PdfWriteException('$error');
    }
  }
}

typedef _Job = ({
  List<PageExport> pages,
  Map<String, String> pdfPaths,
  String path,
});

/// Maps a point on a page as it shows to the page's own PDF coordinates.
typedef _ToPdf = (double, double) Function(double x, double y);

const _noFill = 0;
const _roundCap = 1;
const _roundJoin = 1;

void _writePdf(_Job job) {
  final lib = pdfium.getPdfium(modulePath: Pdfrx.pdfiumModulePath);
  using((arena) {
    final document = lib.FPDF_CreateNewDocument();
    if (document == nullptr) {
      throw const PdfWriteException("Couldn't start a PDF");
    }
    final sources = <String, pdfium.FPDF_DOCUMENT>{};
    pdfium.FPDF_DOCUMENT source(String fileId) =>
        sources[fileId] ??= _openSource(lib, arena, job.pdfPaths[fileId]);
    try {
      for (final (index, page) in job.pages.indexed) {
        final handle = _addPage(lib, arena, document, index, page, source);
        try {
          final toPdf = _pageTransform(lib, arena, handle);
          for (final shape in [...page.paper, ...page.ink]) {
            _addShape(lib, arena, handle, shape, toPdf);
          }
          if (lib.FPDFPage_GenerateContent(handle) == 0) {
            throw PdfWriteException("Couldn't draw on page ${index + 1}");
          }
        } finally {
          lib.FPDF_ClosePage(handle);
        }
      }
      _save(lib, arena, document, job.path);
    } finally {
      for (final source in sources.values) {
        lib.FPDF_CloseDocument(source);
      }
      lib.FPDF_CloseDocument(document);
    }
  });
}

pdfium.FPDF_DOCUMENT _openSource(pdfium.PDFium lib, Arena arena, String? path) {
  if (path == null) throw const PdfWriteException('A PDF is missing');
  final source = lib.FPDF_LoadDocument(
    path.toNativeUtf8(allocator: arena).cast(),
    nullptr,
  );
  if (source == nullptr) {
    throw PdfWriteException(
      "Couldn't open $path (PDFium error ${lib.FPDF_GetLastError()})",
    );
  }
  return source;
}

pdfium.FPDF_PAGE _addPage(
  pdfium.PDFium lib,
  Arena arena,
  pdfium.FPDF_DOCUMENT document,
  int index,
  PageExport page,
  pdfium.FPDF_DOCUMENT Function(String fileId) source,
) {
  if (page.pdf case final ref?) {
    final indices = arena<Int>()..value = ref.index;
    if (lib.FPDF_ImportPagesByIndex(
          document,
          source(ref.fileId),
          indices,
          1,
          index,
        ) ==
        0) {
      throw PdfWriteException("Couldn't copy page ${ref.index + 1} of a PDF");
    }
    final handle = lib.FPDF_LoadPage(document, index);
    if (handle == nullptr) {
      throw PdfWriteException("Couldn't open page ${index + 1}");
    }
    return handle;
  }
  final handle = lib.FPDFPage_New(document, index, page.width, page.height);
  if (handle == nullptr) {
    throw PdfWriteException("Couldn't add page ${index + 1}");
  }
  return handle;
}

/// PDF coordinates start at the bottom left, and a page may be turned a
/// quarter at a time to show, so ink placed on the page as it shows has to
/// be moved there.
_ToPdf _pageTransform(pdfium.PDFium lib, Arena arena, pdfium.FPDF_PAGE page) {
  final box = arena<pdfium.FS_RECTF>();
  if (lib.FPDF_GetPageBoundingBox(page, box) == 0) {
    throw const PdfWriteException("Couldn't measure a page");
  }
  final left = math.min(box.ref.left, box.ref.right);
  final right = math.max(box.ref.left, box.ref.right);
  final bottom = math.min(box.ref.top, box.ref.bottom);
  final top = math.max(box.ref.top, box.ref.bottom);
  return switch (lib.FPDFPage_GetRotation(page)) {
    1 => (x, y) => (left + y, bottom + x),
    2 => (x, y) => (right - x, bottom + y),
    3 => (x, y) => (right - y, top - x),
    _ => (x, y) => (left + x, top - y),
  };
}

void _addShape(
  pdfium.PDFium lib,
  Arena arena,
  pdfium.FPDF_PAGE page,
  PdfShape shape,
  _ToPdf toPdf,
) {
  final path = shape.path;
  if (path.length < 3 || path[0] != PdfPathBuilder.move) return;
  final (startX, startY) = toPdf(path[1], path[2]);
  final object = lib.FPDFPageObj_CreateNewPath(startX, startY);
  if (object == nullptr) {
    throw const PdfWriteException("Couldn't make a shape");
  }
  var inserted = false;
  try {
    for (var i = 3; i < path.length;) {
      switch (path[i]) {
        case PdfPathBuilder.move:
          final (x, y) = toPdf(path[i + 1], path[i + 2]);
          lib.FPDFPath_MoveTo(object, x, y);
          i += 3;
        case PdfPathBuilder.line:
          final (x, y) = toPdf(path[i + 1], path[i + 2]);
          lib.FPDFPath_LineTo(object, x, y);
          i += 3;
        case PdfPathBuilder.curve:
          final (x1, y1) = toPdf(path[i + 1], path[i + 2]);
          final (x2, y2) = toPdf(path[i + 3], path[i + 4]);
          final (x, y) = toPdf(path[i + 5], path[i + 6]);
          lib.FPDFPath_BezierTo(object, x1, y1, x2, y2, x, y);
          i += 7;
        case PdfPathBuilder.close:
          lib.FPDFPath_Close(object);
          i += 1;
        default:
          throw PdfWriteException('Unknown path step ${path[i]}');
      }
    }
    final color = shape.color;
    final alpha = (color >> 24) & 0xFF;
    final red = (color >> 16) & 0xFF;
    final green = (color >> 8) & 0xFF;
    final blue = color & 0xFF;
    if (shape.lineWidth case final width?) {
      lib
        ..FPDFPageObj_SetStrokeColor(object, red, green, blue, alpha)
        ..FPDFPageObj_SetStrokeWidth(object, width);
      if (shape.roundEnds) {
        lib
          ..FPDFPageObj_SetLineCap(object, _roundCap)
          ..FPDFPageObj_SetLineJoin(object, _roundJoin);
      }
      lib.FPDFPath_SetDrawMode(object, _noFill, 1);
    } else {
      lib
        ..FPDFPageObj_SetFillColor(object, red, green, blue, alpha)
        ..FPDFPath_SetDrawMode(object, pdfium.FPDF_FILLMODE_WINDING, 0);
    }
    if (shape.multiply) {
      lib.FPDFPageObj_SetBlendMode(
        object,
        'Multiply'.toNativeUtf8(allocator: arena).cast(),
      );
    }
    lib.FPDFPage_InsertObject(page, object);
    inserted = true;
  } finally {
    // Once inserted, the page owns the shape.
    if (!inserted) lib.FPDFPageObj_Destroy(object);
  }
}

typedef _WriteBlock = Int Function(
  Pointer<pdfium.FPDF_FILEWRITE_> self,
  Pointer<Void> data,
  UnsignedLong size,
);

void _save(
  pdfium.PDFium lib,
  Arena arena,
  pdfium.FPDF_DOCUMENT document,
  String path,
) {
  final file = File(path).openSync(mode: FileMode.write);
  Object? writeError;
  // PDFium calls this from inside FPDF_SaveAsCopy, on this thread.
  final writeBlock = NativeCallable<_WriteBlock>.isolateLocal((
    Pointer<pdfium.FPDF_FILEWRITE_> self,
    Pointer<Void> data,
    int size,
  ) {
    try {
      file.writeFromSync(data.cast<Uint8>().asTypedList(size));
      return 1;
    } catch (error) {
      writeError ??= error;
      return 0;
    }
  }, exceptionalReturn: 0);
  try {
    final fileWrite = arena<pdfium.FPDF_FILEWRITE_>();
    fileWrite.ref
      ..version = 1
      ..WriteBlock = writeBlock.nativeFunction;
    final saved = lib.FPDF_SaveAsCopy(document, fileWrite, 0);
    if (writeError case final error?) {
      throw PdfWriteException("Couldn't write $path: $error");
    }
    if (saved == 0) throw const PdfWriteException("Couldn't save the PDF");
  } finally {
    writeBlock.close();
    file.closeSync();
  }
}
