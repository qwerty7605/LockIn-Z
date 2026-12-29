/// Sizes of paper for a notebook's pages, standing up, in points (1/72 of
/// an inch). Stored by name, so values can be added but never renamed.
enum PageSize {
  a4(595.28, 841.89),

  /// US letter, the "short" bond paper of the Philippines.
  letter(612, 792),

  /// Folio, 8.5 by 13 inches, the "long" bond paper of the Philippines.
  long(612, 936),
  a5(419.53, 595.28),
  b5(498.9, 708.66),
  square(595.28, 595.28),

  /// Twice as tall as it's wide, to fill a phone held upright.
  phone(595.28, 1190.56);

  const PageSize(this.width, this.height);

  final double width;
  final double height;
}
