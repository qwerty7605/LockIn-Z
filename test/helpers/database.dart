import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';

/// Runs a widget test with a fresh in-memory database.
///
/// The database is closed inside the test, as drift requires: drift starts a
/// short timer whenever a stream query closes, and Flutter fails any widget
/// test that still has a timer pending once its widgets are gone. A tearDown
/// would run too late.
void testWidgetsWithDatabase(
  String description,
  Future<void> Function(WidgetTester tester, AppDatabase db) body,
) {
  testWidgets(description, (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    try {
      await body(tester, db);
    } finally {
      await db.close();
    }
  });
}
