import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/dropped_images.dart';

void main() {
  test('reads the drops Android sends', () {
    final drop = DroppedImages.dropFrom({
      'x': 120.0,
      'y': 340.5,
      'images': [
        {'path': '/cache/dropped/0/Capture.png', 'name': 'Capture.png'},
        {'path': '/cache/dropped/1/Image', 'name': 'Image'},
      ],
      'failed': 1,
    });

    expect((drop.x, drop.y), (120.0, 340.5));
    expect(drop.files, [
      (path: '/cache/dropped/0/Capture.png', name: 'Capture.png'),
      (path: '/cache/dropped/1/Image', name: 'Image'),
    ]);
    expect(drop.failed, 1);
  });
}
