import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/calculation.dart';

void main() {
  String result(String sum, {bool degrees = true}) =>
      formatResult(calculate(sum, degrees: degrees));

  test('sums come out as in school', () {
    for (final (sum, expected) in [
      ('2+3×4', '14'),
      ('(2+3)×4', '20'),
      ('10−4−3', '3'),
      ('100÷8÷2', '6.25'),
      ('0.1+0.2', '0.3'),
      ('2^3^2', '512'),
      ('−2^2', '−4'),
      ('−2²', '−4'),
      ('(−2)²', '4'),
      ('2^−1', '0.5'),
      ('3×−2', '−6'),
      ('√16+√(9)', '7'),
      ('2√9', '6'),
      ('2(3+4)', '14'),
      ('(1+1)(2+2)', '8'),
      ('5!', '120'),
      ('2(3', '6'),
      ('1÷3', '0.333333333333'),
      ('1,000×2', '2000'),
      ('.5+1.', '1.5'),
      ('2^60', '1.152921505×10^18'),
      ('1÷10^12', '1×10^−12'),
      ('123456789012×10', '1234567890120'),
    ]) {
      expect(result(sum), expected, reason: sum);
    }
  });

  test('percents work as on phones', () {
    expect(result('200+10%'), '220');
    expect(result('200−10%'), '180');
    expect(result('200×10%'), '20');
    expect(result('50%'), '0.5');
    expect(result('50%+1'), '1.5');
  });

  test('angles are in degrees or radians', () {
    expect(result('sin(30)'), '0.5');
    expect(result('cos(90)'), '0');
    expect(result('tan(45)'), '1');
    expect(result('asin(1)'), '90');
    expect(result('sin(π÷2)', degrees: false), '1');
    expect(result('2πe', degrees: false), startsWith('17.0794'));
    expect(result('log(1000)+ln(e)'), '4');
  });

  test('what has no answer says why, and never stops the app', () {
    for (final sum in [
      '',
      '2+',
      '(',
      '1÷0',
      '1÷(2−2)',
      '√(−1)',
      'ln(0)',
      'asin(2)',
      'tan(90)',
      '171!',
      '2.5!',
      '9^9^9^9',
      '(−8)^0.5',
      '1.2.3+',
      'hello',
      '2)3',
      '%',
      '(' * 200,
      '√' * 200,
      '−' * 200,
      '9' * 5000,
    ]) {
      expect(
        () => calculate(sum),
        throwsA(isA<CalculationException>()),
        reason: sum.length > 20 ? '${sum[0]} many times' : sum,
      );
    }
  });
}
