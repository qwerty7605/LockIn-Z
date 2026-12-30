import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_lock.dart';

void main() {
  test('how the app is locked comes back as it was', () {
    for (final after in AppLock.times) {
      for (final hidesNotes in [true, false]) {
        final lock = AppLock(isOn: true, after: after, hidesNotes: hidesNotes);
        expect(AppLock.fromJson(lock.toJson()), lock);
      }
    }
  });

  test("what isn't right is as it is at first", () {
    for (final json in [
      null,
      7,
      'on',
      const <Object?>[],
      const <String, Object?>{},
      const {'on': 'yes', 'after': '60', 'hides': 7},
      const {'on': 1, 'after': -60, 'hides': null},
    ]) {
      expect(AppLock.fromJson(json), const AppLock(), reason: '$json');
    }
    // A time that can't be picked could leave it open for good.
    for (final after in [31536000, 61, double.infinity, double.nan, null]) {
      expect(
        AppLock.fromJson({'on': true, 'after': after}),
        const AppLock(isOn: true),
        reason: '$after',
      );
    }
  });
}
