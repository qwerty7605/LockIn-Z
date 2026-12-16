/// How a kept image file is stored. Stored by name, so values can be added
/// but never renamed.
enum ImageFormat {
  png('png', 'image/png'),
  jpeg('jpg', 'image/jpeg');

  const ImageFormat(this.extension, this.mimeType);

  /// The file name's extension, without the dot.
  final String extension;
  final String mimeType;
}

/// An image file the app keeps for a notebook, which its pages show.
class ImageFile {
  const ImageFile({
    required this.id,
    required this.notebookId,
    required this.name,
    required this.format,
    required this.width,
    required this.height,
  });

  final String id;
  final String notebookId;

  /// What the file was called where it came from, like `Screenshot.png`.
  final String name;
  final ImageFormat format;

  /// Its size in pixels, the right way up.
  final int width;
  final int height;
}

/// An image on a page. Its frame is in page points, from the top left of
/// the page as it shows, like ink.
class PageImage {
  const PageImage({
    required this.id,
    required this.pageId,
    required this.fileId,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.addedAt,
  });

  final String id;
  final String pageId;

  /// The [ImageFile] it shows.
  final String fileId;

  final double x;
  final double y;
  final double width;
  final double height;

  /// When it was put on the page. Images added later lie on top.
  final DateTime addedAt;

  PageImage copyWith({double? x, double? y, double? width, double? height}) =>
      PageImage(
        id: id,
        pageId: pageId,
        fileId: fileId,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        addedAt: addedAt,
      );
}
