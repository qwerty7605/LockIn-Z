import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Offset;

import '../ink/guide.dart';
import 'page_ink.dart';

/// What's being drawn along a tool such as the ruler.
@immutable
class DrawnAlong {
  const DrawnAlong({
    required this.page,
    required this.at,
    required this.measured,
  });

  /// The page it's on, and where its end is there, in page points.
  final PageInk page;
  final Offset at;

  /// How much of it is along the tool.
  final ToolMeasure measured;
}
