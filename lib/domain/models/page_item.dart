/// Something with a frame on a page, like an image or text: where it is in
/// page points, from the top left of the page as it shows, before it's
/// turned.
abstract interface class PageItem {
  double get x;
  double get y;
  double get width;
  double get height;

  /// How far it's turned clockwise about its middle, in radians, from 0 up
  /// to a full turn.
  double get rotation;
}
