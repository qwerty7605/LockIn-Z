import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/phone_clipboard.dart';

void main() {
  test('reads the copy Android sends', () {
    expect(
      PhoneClipboard.fileFrom({
        'path': '/cache/pasted/Capture.png',
        'name': 'Capture.png',
      }),
      (path: '/cache/pasted/Capture.png', name: 'Capture.png'),
    );
    expect(PhoneClipboard.fileFrom({'path': '/cache/pasted/x'}), isNull);
  });
}
