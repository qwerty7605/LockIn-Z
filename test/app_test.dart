import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/app.dart';

void main() {
  testWidgets('opens on the notebook list', (tester) async {
    await tester.pumpWidget(const LockInZApp());

    expect(find.text('Lock In Z'), findsOneWidget);
  });
}
