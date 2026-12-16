import 'dart:ui';

import '../../../domain/models/page_image.dart';

extension PageImageFrame on PageImage {
  /// Where the image is on its page, in page points.
  Rect get frame => Rect.fromLTWH(x, y, width, height);

  /// This image moved to [frame].
  PageImage movedTo(Rect frame) => copyWith(
    x: frame.left,
    y: frame.top,
    width: frame.width,
    height: frame.height,
  );
}
