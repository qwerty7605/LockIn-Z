import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset;

import 'page_ink.dart';

/// What's being drawn along the ruler.
@immutable
class DrawnAlong {
  const DrawnAlong({
    required this.page,
    required this.at,
    required this.length,
  });

  /// The page it's on, and where its end is there, in page points.
  final PageInk page;
  final Offset at;

  /// How long it is, in page points.
  final double length;
}
