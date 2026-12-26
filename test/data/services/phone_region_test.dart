import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/phone_region.dart';

void main() {
  test('Philippine time is told from the same time elsewhere', () {
    bool isIt(String name, int hours) =>
        PhoneRegion.isPhilippineTime(name, Duration(hours: hours));
    expect(isIt('PST', 8), isTrue);
    expect(isIt('PHT', 8), isTrue);
    // Singapore and China.
    expect(isIt('+08', 8), isFalse);
    expect(isIt('CST', 8), isFalse);
    // Los Angeles.
    expect(isIt('PST', -8), isFalse);
    expect(isIt('UTC', 0), isFalse);
  });
}
