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

  test('inches are for phones in the United States, not for all that speak '
      'American English', () {
    bool isIt(String? country, num hours) => PhoneRegion.isAmerican(
      country,
      Duration(minutes: (hours * 60).round()),
    );
    // New York in summer, Los Angeles in winter, Hawaii.
    expect(isIt('US', -4), isTrue);
    expect(isIt('US', -8), isTrue);
    expect(isIt('US', -10), isTrue);
    // Manila, Mumbai, London, São Paulo.
    expect(isIt('US', 8), isFalse);
    expect(isIt('US', 5.5), isFalse);
    expect(isIt('US', 0), isFalse);
    expect(isIt('US', -3), isFalse);
    expect(isIt('CA', -5), isFalse);
    expect(isIt(null, -5), isFalse);
  });
}
