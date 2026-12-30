import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/backup/widgets/backup_time.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('says when a backup was made the way people do', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (inner) {
            context = inner;
            return const SizedBox();
          },
        ),
      ),
    );
    final now = DateTime(2027, 1, 1, 8);
    String day(DateTime time) => backupDayText(context, time, now: now);

    expect(
      backupTimeText(context, DateTime(2027, 1, 1, 7, 5), now: now),
      'today, 7:05 AM',
    );
    expect(
      backupTimeText(context, DateTime(2026, 12, 31, 21, 30), now: now),
      'yesterday, 9:30 PM',
    );
    expect(day(DateTime(2026, 12, 25)), 'Fri, Dec 25, 2026');
    // A clock set back since then.
    expect(day(DateTime(2027, 1, 5)), 'Tue, Jan 5');
    // As a file says it.
    expect(day(DateTime(2027, 1, 1, 7, 5).toUtc()), 'today');
  });
}
