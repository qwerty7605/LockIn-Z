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
  });

  /// A4 in PDF points (1/72 inch), the unit of all page coordinates. Pages
  /// imported from PDFs will bring their own sizes.
  static const width = 595.28;
  static const height = 841.89;

  final String id;
  final String notebookId;

  /// Zero-based place in the notebook.
  final int position;

  final PaperStyle paper;
}
