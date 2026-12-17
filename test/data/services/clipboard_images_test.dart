import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/clipboard_images.dart';

void main() {
  test('reads the copy Android sends', () {
    expect(
      ClipboardImages.fileFrom({
        'path': '/cache/pasted/Capture.png',
        'name': 'Capture.png',
      }),
      (path: '/cache/pasted/Capture.png', name: 'Capture.png'),
    );
    expect(ClipboardImages.fileFrom({'path': '/cache/pasted/x'}), isNull);
  });
}
