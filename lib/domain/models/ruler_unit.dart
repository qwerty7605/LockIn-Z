/// What the ruler measures in.
enum RulerUnit {
  centimeters,
  inches;

  /// Page points in an inch and in a centimeter.
  static const pointsPerInch = 72.0;
  static const pointsPerCentimeter = pointsPerInch / 2.54;

  /// How many of a ruler's smallest marks a whole one has: millimeters, or
  /// sixteenths of an inch.
  int get parts => this == inches ? 16 : 10;

  /// How far apart those are, in page points.
  double get part =>
      (this == inches ? pointsPerInch : pointsPerCentimeter) / parts;

  /// How long [points] on a page are, in words, as read off a ruler: to the
  /// millimeter, such as "4.2 cm", or to the sixteenth of an inch, such as
  /// "1 5/8 in".
  String lengthOf(double points) {
    if (this == centimeters) {
      return '${(points / pointsPerCentimeter).toStringAsFixed(1)} cm';
    }
    final sixteenths = (points / pointsPerInch * 16).round();
    final (whole, rest) = (sixteenths ~/ 16, sixteenths % 16);
    final share = rest.gcd(16);
    return [
      if (whole > 0 || rest == 0) '$whole',
      if (rest > 0) '${rest ~/ share}/${16 ~/ share}',
      'in',
    ].join(' ');
  }
}
