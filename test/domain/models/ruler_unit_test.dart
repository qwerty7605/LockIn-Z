import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/ruler_unit.dart';

void main() {
  test('lengths are written as read off a ruler', () {
    String cm(double centimeters) => RulerUnit.centimeters.lengthOf(
      centimeters * RulerUnit.pointsPerCentimeter,
    );
    String inches(double inches) =>
        RulerUnit.inches.lengthOf(inches * RulerUnit.pointsPerInch);

    expect(cm(0), '0.0 cm');
    expect(cm(4.2), '4.2 cm');
    // To the nearest millimeter.
    expect(cm(4.24), '4.2 cm');
    expect(cm(4.26), '4.3 cm');
    expect(cm(12), '12.0 cm');

    expect(inches(0), '0 in');
    expect(inches(3), '3 in');
    expect(inches(1 / 16), '1/16 in');
    expect(inches(0.5), '1/2 in');
    expect(inches(1.625), '1 5/8 in');
    expect(inches(2.75), '2 3/4 in');
    // To the nearest sixteenth, which can be a whole one.
    expect(inches(1.99), '2 in');
    expect(inches(0.01), '0 in');
  });

  test('an inch is 2.54 centimeters', () {
    const inch = RulerUnit.pointsPerInch;
    expect(RulerUnit.inches.lengthOf(inch), '1 in');
    expect(RulerUnit.centimeters.lengthOf(inch), '2.5 cm');
    expect(RulerUnit.centimeters.lengthOf(10 * inch), '25.4 cm');
  });
}
