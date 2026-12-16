/// The ruling printed on a page. Stored by name, so values can be added but
/// never renamed.
enum PaperStyle { blank, lined, grid, dotted }

/// One page of a notebook.
class NotebookPage {
  const NotebookPage({
    required this.id,
    required this.notebookId,
    required this.position,
    this.paper = PaperStyle.blank,
    this.width = a4Width,
    this.height = a4Height,
  });

  /// A4 in PDF points (1/72 inch), the size of new notebooks' pages.
  static const a4Width = 595.28;
  static const a4Height = 841.89;

  final String id;
  final String notebookId;

  /// Zero-based place in the notebook.
  final int position;

  final PaperStyle paper;

  /// The page's size in PDF points, the unit of its coordinates. Pages from
  /// PDFs keep the size they have there.
  final double width;
  final double height;
}
