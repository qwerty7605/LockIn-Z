import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/widgets/player_bar.dart';

void main() {
  test('shows speeds without needless decimals', () {
    expect(PlayerBar.speeds.map(speedLabel), [
      '0.75×',
      '1×',
      '1.25×',
      '1.5×',
      '2×',
    ]);
  });
}
