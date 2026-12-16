import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/app.dart';
import 'package:lockin_z/config/dependencies.dart';
import 'package:provider/provider.dart';

import 'helpers/database.dart';

void main() {
  testWidgetsWithDatabase('opens on the notebook list', (tester, db) async {
    await tester.pumpWidget(
      MultiProvider(providers: appProviders(db), child: const LockInZApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lock In Z'), findsOneWidget);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });
}
