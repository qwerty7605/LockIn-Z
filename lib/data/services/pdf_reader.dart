import 'dart:ui' show Size;

import 'package:pdfrx/pdfrx.dart';

/// Reads PDF files with pdfrx.
class PdfReader {
  const PdfReader();

  /// The size of each page of the PDF at [path] in points, as the page shows:
  /// rotated pages come back rotated. Throws if the file isn't a PDF that can
  /// be read, or needs a password.
  Future<List<Size>> pageSizes(String path) async {
    // Sets pdfrx up the first time; does nothing after that.
    await pdfrxFlutterInitialize();
    final document = await PdfDocument.openFile(path);
    try {
      return [for (final page in document.pages) Size(page.width, page.height)];
    } finally {
      await document.dispose();
    }
  }
}
