import 'dart:ui';

import '../../../domain/models/page_image.dart';

extension PageImageFrame on PageImage {
  /// Where the image is on its page, in page points: the part of the
  /// picture it shows.
  Rect get frame => Rect.fromLTWH(x, y, width, height);

  /// Where the whole picture would be, uncropped, in page points.
  Rect get wholeFrame {
    final width = this.width / crop.width;
    final height = this.height / crop.height;
    return Rect.fromLTWH(
      x - crop.left * width,
      y - crop.top * height,
      width,
      height,
    );
  }

  /// This image showing [crop] of its picture, with what it still shows
  /// where it was.
  PageImage croppedTo(ImageCrop crop) {
    final whole = wholeFrame;
    return copyWith(
      x: whole.left + crop.left * whole.width,
      y: whole.top + crop.top * whole.height,
      width: crop.width * whole.width,
      height: crop.height * whole.height,
      crop: crop,
    );
  }

  /// This image moved to [frame].
  PageImage movedTo(Rect frame) => copyWith(
    x: frame.left,
    y: frame.top,
    width: frame.width,
    height: frame.height,
  );
}
