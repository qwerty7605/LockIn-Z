/// Images dropped on the app from another app.
class ImageDrop {
  const ImageDrop({
    required this.x,
    required this.y,
    required this.files,
    this.failed = 0,
  });

  /// Where they were dropped, in physical pixels from the top-left corner
  /// of the app's view.
  final double x;
  final double y;

  /// Copies of the images: where each is and its name.
  final List<({String path, String name})> files;

  /// How many of the dropped images couldn't be copied.
  final int failed;
}
