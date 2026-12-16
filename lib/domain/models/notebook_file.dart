/// Notebook files: `.lockinz` files holding whole notebooks, with their
/// ink, PDFs and recordings, to move them to another phone or person.
abstract final class NotebookFile {
  static const extension = 'lockinz';

  /// What notebook files are shared as. They're ZIP archives.
  static const mimeType = 'application/zip';
}
