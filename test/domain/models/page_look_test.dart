import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_look.dart';

void main() {
  test('starts as the photo on a page, and as white paper when scanning', () {
    const looks = PageLooks();

    expect(looks.photo, PageLook.photo);
    expect(looks.scan, PageLook.whitePaper);
  });

  test('stays the same once saved and read again', () {
    for (final photo in PageLook.values) {
      for (final scan in PageLook.values) {
        final looks = PageLooks(photo: photo, scan: scan);
        expect(PageLooks.fromJson(looks.toJson()), looks);
      }
    }
  });

  test('keeps what is usable of damaged settings', () {
    for (final damaged in [
      null,
      3,
      'photo',
      const <Object?>[],
      const {'photo': 1, 'scan': <Object?>[]},
      const {'photo': 'sepia', 'scan': null},
    ]) {
      expect(PageLooks.fromJson(damaged), const PageLooks());
    }
    expect(
      PageLooks.fromJson(const {'photo': 'blackAndWhite', 'scan': 'sepia'}),
      const PageLooks(photo: PageLook.blackAndWhite),
    );
  });
}
