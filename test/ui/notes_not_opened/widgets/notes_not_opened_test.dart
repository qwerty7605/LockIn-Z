import 'package:drift/native.dart' show SqliteException;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/safe_upgrade.dart';
import 'package:lockin_z/ui/notes_not_opened/widgets/notes_not_opened.dart';

import '../../../helpers/database.dart';
import '../../../helpers/problems.dart';

void main() {
  late FakeEmailApp email;
  late int tries;

  Future<void> show(
    WidgetTester tester,
    AppDatabase db,
    Object error, {
    String reportsTo = 'reports@example.com',
  }) async {
    email = FakeEmailApp();
    tries = 0;
    await tester.pumpWidget(
      NotesNotOpened(
        error: error,
        stack: StackTrace.current,
        problems: someProblems(db, email: email, reportsTo: reportsTo),
        onRetry: () async => tries++,
      ),
    );
    addTearDown(() => tester.pump(const Duration(seconds: 3)));
  }

  final damaged = SqliteException(
    extendedResultCode: 11,
    message: 'malformed: Biology',
  );

  testWidgetsWithDatabase('says the notes are still there, and tries again', (
    tester,
    db,
  ) async {
    await show(tester, db, damaged);
    expect(find.text("Your notes didn't open"), findsOne);
    expect(find.textContaining("Don't uninstall"), findsOne);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(tries, 1);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgetsWithDatabase('an email tells what went wrong, not what they say', (
    tester,
    db,
  ) async {
    await show(tester, db, damaged);
    await tester.tap(find.text('Report it by email'));
    await tester.pumpAndSettle();
    final text = email.messages.single.text;
    expect(text, contains('SqliteException'));
    expect(text, isNot(contains('Biology')));

    email.isThere = false;
    await tester.tap(find.text('Report it by email'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't open an email app."), findsOne);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgetsWithDatabase('an older app asks to be updated', (
    tester,
    db,
  ) async {
    await show(tester, db, const NewerNotesException());
    expect(find.text('Please update LockIn Z'), findsOne);
    expect(find.text('Report it by email'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgetsWithDatabase('without an address there is nobody to write to', (
    tester,
    db,
  ) async {
    await show(tester, db, damaged, reportsTo: '');
    expect(find.text('Report it by email'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });
}
