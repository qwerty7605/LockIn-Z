import 'dart:collection';
import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as img;
import 'package:pdfium_dart/pdfium_dart.dart' as pdfium;
import 'package:pdfrx/pdfrx.dart';

import '../../domain/models/page_export.dart';
import '../../domain/models/page_image.dart';
import 'picture_bytes.dart';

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
  /// files at [pdfPaths], by file ID, so their text stays text. Images are
  /// read from their files: JPEG photos go in as they are, without what
  /// their files tell besides, and PNG images as their pixels.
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
    // One copy of each font, however much text is in it. The same file is
    // the same object here too.
    final fonts = HashMap<Uint8List, pdfium.FPDF_FONT>.identity();
    pdfium.FPDF_FONT font(Uint8List bytes) =>
        fonts[bytes] ??= _loadFont(lib, document, bytes);
    pdfium.FPDF_DOCUMENT source(String fileId) =>
        sources[fileId] ??= _openSource(lib, arena, job.pdfPaths[fileId]);
    try {
      for (final (index, page) in job.pages.indexed) {
        final handle = _addPage(lib, arena, document, index, page, source);
        try {
          final toPdf = _pageTransform(lib, arena, handle);
          for (final shape in page.paper) {
            _addShape(lib, arena, handle, shape, toPdf);
          }
          for (final image in page.images) {
            _addImage(lib, arena, document, handle, image, toPdf);
          }
          for (final text in page.texts) {
            for (final shape in text.behind) {
              _addShape(lib, arena, handle, shape, toPdf);
            }
            _addText(lib, arena, document, handle, text, font, toPdf);
            _addNote(lib, arena, handle, text, toPdf);
          }
          for (final shape in page.ink) {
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
      fonts.values.forEach(lib.FPDFFont_Close);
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

void _addImage(
  pdfium.PDFium lib,
  Arena arena,
  pdfium.FPDF_DOCUMENT document,
  pdfium.FPDF_PAGE page,
  ImageExport image,
  _ToPdf toPdf,
) {
  final Uint8List bytes;
  try {
    // The PDF would keep where the photo was taken, for anyone to find.
    bytes = withoutDetails(image.bytes ?? File(image.path!).readAsBytesSync());
  } on FileSystemException catch (error) {
    throw PdfWriteException("Couldn't read an image: ${error.message}");
  }
  final object = lib.FPDFPageObj_NewImageObj(document);
  if (object == nullptr) {
    throw const PdfWriteException("Couldn't make an image");
  }
  var inserted = false;
  try {
    var orientation = 1;
    if (image.crop.isWhole) {
      switch (image.format) {
        case ImageFormat.jpeg:
          _loadJpeg(lib, arena, object, bytes);
          orientation = img.decodeJpgExif(bytes)?.imageIfd.orientation ?? 1;
        case ImageFormat.png:
          _loadPixels(lib, object, _decodePng(bytes));
      }
    } else {
      // Only the part that shows goes in, so what's cropped off can't be
      // found in the PDF. It's the right way up already.
      final part = _cropped(image.format, bytes, image.crop);
      switch (image.format) {
        case ImageFormat.jpeg:
          _loadJpeg(lib, arena, object, img.encodeJpg(part, quality: 92));
        case ImageFormat.png:
          _loadPixels(lib, object, part);
      }
    }
    final (a, b, c, d, e, f) = _imageMatrix(image, orientation, toPdf);
    if (lib.FPDFImageObj_SetMatrix(object, a, b, c, d, e, f) == 0) {
      throw const PdfWriteException("Couldn't place an image");
    }
    lib.FPDFPage_InsertObject(page, object);
    inserted = true;
  } finally {
    // Once inserted, the page owns the image.
    if (!inserted) lib.FPDFPageObj_Destroy(object);
  }
}

const _trueType = 2;

pdfium.FPDF_FONT _loadFont(
  pdfium.PDFium lib,
  pdfium.FPDF_DOCUMENT document,
  Uint8List bytes,
) {
  final data = malloc<Uint8>(bytes.length);
  try {
    data.asTypedList(bytes.length).setAll(0, bytes);
    // By glyph rather than by a small set of characters, so any letter in
    // the font works. PDFium copies the file into the PDF.
    final font = lib.FPDFText_LoadFont(
      document,
      data,
      bytes.length,
      _trueType,
      1,
    );
    if (font == nullptr) throw const PdfWriteException("Couldn't use a font");
    return font;
  } finally {
    malloc.free(data);
  }
}

/// Adds the sticky note of [text], if it is one, over its sign.
void _addNote(
  pdfium.PDFium lib,
  Arena arena,
  pdfium.FPDF_PAGE page,
  TextExport text,
  _ToPdf toPdf,
) {
  final note = text.note;
  if (note == null) return;
  final half = text.noteSide / 2;
  final (x1, y1) = toPdf(text.middleX - half, text.middleY - half);
  final (x2, y2) = toPdf(text.middleX + half, text.middleY + half);
  final rect = arena<pdfium.FS_RECTF>();
  rect.ref
    ..left = math.min(x1, x2)
    ..right = math.max(x1, x2)
    ..bottom = math.min(y1, y2)
    ..top = math.max(y1, y2);
  final made = lib.FPDFPage_CreateAnnot(page, pdfium.FPDF_ANNOT_TEXT);
  if (made == nullptr) throw const PdfWriteException("Couldn't add a note");
  try {
    final done =
        lib.FPDFAnnot_SetRect(made, rect) != 0 &&
        lib.FPDFAnnot_SetStringValue(
              made,
              'Contents'.toNativeUtf8(allocator: arena).cast(),
              note.toNativeUtf16(allocator: arena).cast(),
            ) !=
            0;
    if (!done) throw const PdfWriteException("Couldn't write a note");
    // Its color, and printed with the page.
    lib.FPDFAnnot_SetColor(
      made,
      pdfium.FPDFANNOT_COLORTYPE.FPDFANNOT_COLORTYPE_Color,
      (text.color >> 16) & 0xFF,
      (text.color >> 8) & 0xFF,
      text.color & 0xFF,
      255,
    );
    lib.FPDFAnnot_SetFlags(made, _printed);
  } finally {
    lib.FPDFPage_CloseAnnot(made);
  }
}

/// A note's flag that says it's on paper too.
const _printed = 4;

/// How far the tops of letters that lean are to the right, as a share of
/// their height, and how thick the outline of bold ones is, as a share of
/// their size: about as on screen.
const _lean = 0.25;
const _boldOutline = 0.035;

void _addText(
  pdfium.PDFium lib,
  Arena arena,
  pdfium.FPDF_DOCUMENT document,
  pdfium.FPDF_PAGE page,
  TextExport text,
  pdfium.FPDF_FONT Function(Uint8List bytes) font,
  _ToPdf toPdf,
) {
  final cos = math.cos(text.rotation);
  final sin = math.sin(text.rotation);
  (double, double) place(double x, double y) => toPdf(
    text.middleX + (x - text.middleX) * cos - (y - text.middleY) * sin,
    text.middleY + (x - text.middleX) * sin + (y - text.middleY) * cos,
  );
  for (final word in text.words) {
    final object = lib.FPDFPageObj_CreateTextObj(
      document,
      font(text.font),
      text.fontSize,
    );
    if (object == nullptr) {
      throw const PdfWriteException("Couldn't make text");
    }
    // Letters start at the origin, with x to the right and y up.
    final (e, f) = place(word.x, word.baseline);
    final (rightX, rightY) = place(word.x + 1, word.baseline);
    final (upX, upY) = place(word.x, word.baseline - 1);
    final matrix = arena<pdfium.FS_MATRIX>();
    matrix.ref
      ..a = rightX - e
      ..b = rightY - f
      // Letters that lean have their tops further right.
      ..c = upX - e + (text.italic ? (rightX - e) * _lean : 0)
      ..d = upY - f + (text.italic ? (rightY - f) * _lean : 0)
      ..e = e
      ..f = f;
    final color = text.color;
    final done =
        lib.FPDFText_SetText(
              object,
              word.text.toNativeUtf16(allocator: arena).cast(),
            ) !=
            0 &&
        lib.FPDFPageObj_SetFillColor(
              object,
              (color >> 16) & 0xFF,
              (color >> 8) & 0xFF,
              color & 0xFF,
              (color >> 24) & 0xFF,
            ) !=
            0 &&
        // The outline too makes letters bolder, in any font.
        (!text.bold ||
            lib.FPDFTextObj_SetTextRenderMode(
                      object,
                      pdfium
                          .FPDF_TEXT_RENDERMODE
                          .FPDF_TEXTRENDERMODE_FILL_STROKE,
                    ) !=
                    0 &&
                lib.FPDFPageObj_SetStrokeColor(
                      object,
                      (color >> 16) & 0xFF,
                      (color >> 8) & 0xFF,
                      color & 0xFF,
                      (color >> 24) & 0xFF,
                    ) !=
                    0 &&
                lib.FPDFPageObj_SetStrokeWidth(
                      object,
                      text.fontSize * _boldOutline,
                    ) !=
                    0) &&
        lib.FPDFPageObj_SetMatrix(object, matrix) != 0;
    if (!done) {
      lib.FPDFPageObj_Destroy(object);
      throw const PdfWriteException("Couldn't write text");
    }
    lib.FPDFPage_InsertObject(page, object);
  }
}

typedef _GetBlock = Int Function(
  Pointer<Void> param,
  UnsignedLong position,
  Pointer<UnsignedChar> buffer,
  UnsignedLong size,
);

/// Puts the JPEG file [bytes] into [object] as they are, so the photo
/// loses nothing.
void _loadJpeg(
  pdfium.PDFium lib,
  Arena arena,
  pdfium.FPDF_PAGEOBJECT object,
  Uint8List bytes,
) {
  // PDFium calls this from inside FPDFImageObj_LoadJpegFileInline, on this
  // thread, and copies what it reads.
  final getBlock = NativeCallable<_GetBlock>.isolateLocal((
    Pointer<Void> param,
    int position,
    Pointer<UnsignedChar> buffer,
    int size,
  ) {
    if (position + size > bytes.length) return 0;
    buffer.cast<Uint8>().asTypedList(size).setRange(0, size, bytes, position);
    return 1;
  }, exceptionalReturn: 0);
  try {
    final file = arena<pdfium.FPDF_FILEACCESS>();
    file.ref
      ..m_FileLen = bytes.length
      ..m_GetBlock = getBlock.nativeFunction
      ..m_Param = nullptr;
    if (lib.FPDFImageObj_LoadJpegFileInline(nullptr, 0, object, file) == 0) {
      throw const PdfWriteException("Couldn't read a JPEG image");
    }
  } finally {
    getBlock.close();
  }
}

img.Image _decodePng(Uint8List bytes) =>
    img.decodePng(bytes) ??
    (throw const PdfWriteException("Couldn't read a PNG image"));

/// The part of the picture in [bytes] that [crop] shows, the right way up,
/// without the photo's details, such as where it was taken.
img.Image _cropped(ImageFormat format, Uint8List bytes, ImageCrop crop) {
  final whole = switch (format) {
    ImageFormat.jpeg => switch (img.decodeJpg(bytes)) {
      final photo? => img.bakeOrientation(photo),
      null => throw const PdfWriteException("Couldn't read a JPEG image"),
    },
    ImageFormat.png => _decodePng(bytes),
  };
  final left = (crop.left * whole.width).floor().clamp(0, whole.width - 1);
  final top = (crop.top * whole.height).floor().clamp(0, whole.height - 1);
  final right = (crop.right * whole.width).ceil().clamp(left + 1, whole.width);
  final bottom = (crop.bottom * whole.height).ceil().clamp(
    top + 1,
    whole.height,
  );
  return img.copyCrop(
    whole,
    x: left,
    y: top,
    width: right - left,
    height: bottom - top,
  )..exif = img.ExifData();
}

/// Puts [image]'s pixels into [object], with their see-through parts.
void _loadPixels(
  pdfium.PDFium lib,
  pdfium.FPDF_PAGEOBJECT object,
  img.Image image,
) {
  final seeThrough = image.hasAlpha;
  final pixels8 =
      image.format != img.Format.uint8 ||
          image.numChannels != 4 ||
          image.hasPalette
      ? image.convert(format: img.Format.uint8, numChannels: 4)
      : image;
  final rgba = pixels8.toUint8List();
  // Freed as soon as PDFium has copied it, as a notebook may have many.
  final pixels = malloc<Uint8>(rgba.length);
  try {
    final bgra = pixels.asTypedList(rgba.length);
    for (var i = 0; i < rgba.length; i += 4) {
      bgra[i] = rgba[i + 2];
      bgra[i + 1] = rgba[i + 1];
      bgra[i + 2] = rgba[i];
      bgra[i + 3] = rgba[i + 3];
    }
    final bitmap = lib.FPDFBitmap_CreateEx(
      pixels8.width,
      pixels8.height,
      // An image without see-through parts needs no mask in the PDF.
      seeThrough ? pdfium.FPDFBitmap_BGRA : pdfium.FPDFBitmap_BGRx,
      pixels.cast(),
      pixels8.width * 4,
    );
    if (bitmap == nullptr) {
      throw const PdfWriteException("Couldn't make an image's pixels");
    }
    try {
      if (lib.FPDFImageObj_SetBitmap(nullptr, 0, object, bitmap) == 0) {
        throw const PdfWriteException("Couldn't add an image's pixels");
      }
    } finally {
      lib.FPDFBitmap_Destroy(bitmap);
    }
  } finally {
    malloc.free(pixels);
  }
}

/// The matrix that draws an image's pixels as they're stored into its
/// place on the page: PDF images fill a unit square, from the bottom-left
/// corner of the stored pixels. Photos turned or flipped by their EXIF
/// [orientation] are turned back, as they show everywhere else, and the
/// image is turned as it is on the page.
(double, double, double, double, double, double) _imageMatrix(
  ImageExport image,
  int orientation,
  _ToPdf toPdf,
) {
  final left = image.x;
  final top = image.y;
  final right = image.x + image.width;
  final bottom = image.y + image.height;
  final middleX = image.x + image.width / 2;
  final middleY = image.y + image.height / 2;
  final cos = math.cos(image.rotation);
  final sin = math.sin(image.rotation);
  // [x], [y] turned clockwise about the image's middle.
  (double, double) turned(double x, double y) => (
    middleX + (x - middleX) * cos - (y - middleY) * sin,
    middleY + (x - middleX) * sin + (y - middleY) * cos,
  );
  final topLeft = turned(left, top);
  final topRight = turned(right, top);
  final bottomLeft = turned(left, bottom);
  final bottomRight = turned(right, bottom);
  // Where the stored pixels' bottom-left, bottom-right and top-left
  // corners show.
  final (origin, xEnd, yEnd) = switch (orientation) {
    2 => (bottomRight, bottomLeft, topRight),
    3 => (topRight, topLeft, bottomRight),
    4 => (topLeft, topRight, bottomLeft),
    5 => (topRight, bottomRight, topLeft),
    6 => (topLeft, bottomLeft, topRight),
    7 => (bottomLeft, topLeft, bottomRight),
    8 => (bottomRight, topRight, bottomLeft),
    _ => (bottomLeft, bottomRight, topLeft),
  };
  final (e, f) = toPdf(origin.$1, origin.$2);
  final (xEndX, xEndY) = toPdf(xEnd.$1, xEnd.$2);
  final (yEndX, yEndY) = toPdf(yEnd.$1, yEnd.$2);
  return (xEndX - e, xEndY - f, yEndX - e, yEndY - f, e, f);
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
