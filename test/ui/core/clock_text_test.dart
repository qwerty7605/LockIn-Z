import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/clock_text.dart';

void main() {
  test('shows minutes and seconds, and hours from an hour on', () {
    expect(clockText(Duration.zero), '0:00');
    expect(clockText(const Duration(seconds: 65, milliseconds: 900)), '1:05');
    expect(clockText(const Duration(minutes: 59, seconds: 59)), '59:59');
    expect(
      clockText(const Duration(hours: 1, minutes: 4, seconds: 5)),
      '1:04:05',
    );
    expect(clockText(const Duration(seconds: -3)), '0:00');
  });
}
