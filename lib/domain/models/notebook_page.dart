import 'page_paper.dart';

export 'page_paper.dart';

/// One page of a notebook.
class NotebookPage {
  const NotebookPage({
    required this.id,
    required this.notebookId,
    required this.position,
    this.paper = const PagePaper(),
    this.width = a4Width,
    this.height = a4Height,
    this.pdf,
    this.bookmark,
  });

  /// A4 in PDF points (1/72 inch), the size of new notebooks' pages.
  static const a4Width = 595.28;
  static const a4Height = 841.89;

  final String id;
  final String notebookId;

  /// Zero-based place in the notebook.
  final int position;

  final PagePaper paper;

  /// The page's size in PDF points, the unit of its coordinates. Pages from
  /// PDFs keep the size they have there.
  final double width;
  final double height;

  /// The PDF page shown under the ink, for pages imported from a PDF.
  final PdfPageRef? pdf;

  /// For a bookmarked page, its bookmark's name, empty if it has none;
  /// null when the page isn't bookmarked.
  final String? bookmark;
}

/// A page of a PDF file the app keeps.
class PdfPageRef {
  const PdfPageRef({required this.fileId, required this.index});

  /// The kept PDF file's ID.
  final String fileId;

  /// Zero-based page number in that file.
  final int index;

  @override
  bool operator ==(Object other) =>
      other is PdfPageRef && other.fileId == fileId && other.index == index;

  @override
  int get hashCode => Object.hash(fileId, index);
}
