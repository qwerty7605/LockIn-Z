import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_item.dart';

extension PageItemFrame on PageItem {
  /// Where it is on its page, in page points, before it's turned: for an
  /// image, the part of the picture it shows. It turns about this frame's middle.
  Rect get frame => Rect.fromLTWH(x, y, width, height);

  /// Its corners on the page, turned: top left, top right, bottom right,
  /// then bottom left of the image.
  List<Offset> get corners {
    final frame = this.frame;
    return [
      for (final corner in [
        frame.topLeft,
        frame.topRight,
        frame.bottomRight,
        frame.bottomLeft,
      ])
        _turned(corner),
    ];
  }

  /// The area it covers on its page, turned.
  Rect get bounds {
    if (rotation == 0) return frame;
    final corners = this.corners;
    final xs = [for (final corner in corners) corner.dx];
    final ys = [for (final corner in corners) corner.dy];
    return Rect.fromLTRB(
      xs.reduce(math.min),
      ys.reduce(math.min),
      xs.reduce(math.max),
      ys.reduce(math.max),
    );
  }

  /// Whether [point], on the page, is on it.
  bool covers(Offset point) =>
      frame.contains(turnedAbout(frame.center, point, -rotation));

  /// The spot [across] of the way across it and [down] of the way
  /// down it, on the page: (0, 0) is its top left as it shows.
  Offset pointAt(double across, double down) =>
      _turned(Offset(x + width * across, y + height * down));

  /// [point] in the unturned frame, where it is on the page.
  Offset _turned(Offset point) => turnedAbout(frame.center, point, rotation);
}

extension PageImageFrame on PageImage {
  /// Where the whole picture would be, uncropped, in page points, before
  /// it's turned with the image.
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
  /// where it was, turned as before.
  PageImage croppedTo(ImageCrop crop) {
    final whole = wholeFrame;
    final width = crop.width * whole.width;
    final height = crop.height * whole.height;
    final middle = _turned(
      Offset(
        whole.left + (crop.left + crop.width / 2) * whole.width,
        whole.top + (crop.top + crop.height / 2) * whole.height,
      ),
    );
    return copyWith(
      x: middle.dx - width / 2,
      y: middle.dy - height / 2,
      width: width,
      height: height,
      crop: crop,
    );
  }
}

/// Puts another picture in an image's place.
extension PageImageSwap on PageImage {
  /// This image showing all of [file] instead, as big as fits where it was,
  /// turned as before.
  PageImage showing(ImageFile file) {
    final fit = math.min(width / file.width, height / file.height);
    final size = Size(file.width * fit, file.height * fit);
    return PageImage(
      id: id,
      pageId: pageId,
      fileId: file.id,
      x: x + (width - size.width) / 2,
      y: y + (height - size.height) / 2,
      width: size.width,
      height: size.height,
      rotation: rotation,
      addedAt: addedAt,
    );
  }
}

/// [angle] as images keep it: from 0 up to a full turn, with quarter turns
/// exact.
double normalizedTurn(double angle) {
  const quarter = math.pi / 2;
  final turned = angle % (2 * math.pi);
  final quarters = (turned / quarter).round();
  if ((turned - quarters * quarter).abs() < 1e-9) {
    return (quarters % 4) * quarter;
  }
  return turned;
}

/// [point] turned clockwise by [angle] about [center].
Offset turnedAbout(Offset center, Offset point, double angle) {
  if (angle == 0) return point;
  final cos = math.cos(angle);
  final sin = math.sin(angle);
  final from = point - center;
  return center +
      Offset(from.dx * cos - from.dy * sin, from.dx * sin + from.dy * cos);
}
