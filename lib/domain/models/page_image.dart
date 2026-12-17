import 'page_item.dart';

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

/// The part of a picture an image shows, as shares of the whole picture's
/// width and height, the right way up, from its top left: (0, 0, 1, 1)
/// shows it all. The rest is hidden, not deleted, so a crop can be widened
/// again.
class ImageCrop {
  const ImageCrop(this.left, this.top, this.right, this.bottom);

  /// The whole picture.
  static const whole = ImageCrop(0, 0, 1, 1);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;

  bool get isWhole => this == whole;

  @override
  bool operator ==(Object other) =>
      other is ImageCrop &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'ImageCrop($left, $top, $right, $bottom)';
}

/// An image on a page. Its frame is in page points, from the top left of
/// the page as it shows, like ink.
class PageImage implements PageItem {
  const PageImage({
    required this.id,
    required this.pageId,
    required this.fileId,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.crop = ImageCrop.whole,
    this.rotation = 0,
    required this.addedAt,
  });

  final String id;
  final String pageId;

  /// The [ImageFile] it shows.
  final String fileId;

  /// Where the part of the picture it shows is, in page points, before
  /// it's turned by [rotation].
  @override
  final double x;
  @override
  final double y;
  @override
  final double width;
  @override
  final double height;

  /// The part of the picture it shows.
  final ImageCrop crop;

  /// How far it's turned clockwise about its middle, in radians, from 0 up
  /// to a full turn.
  @override
  final double rotation;

  /// When it was put on the page. Images added later lie on top.
  final DateTime addedAt;

  PageImage copyWith({
    double? x,
    double? y,
    double? width,
    double? height,
    ImageCrop? crop,
    double? rotation,
  }) => PageImage(
    id: id,
    pageId: pageId,
    fileId: fileId,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    crop: crop ?? this.crop,
    rotation: rotation ?? this.rotation,
    addedAt: addedAt,
  );
}
