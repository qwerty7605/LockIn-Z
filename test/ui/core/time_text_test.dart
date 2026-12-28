import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/time_text.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('times are as the phone is set to show them', (tester) async {
    final now = DateTime(2027, 1, 12, 23, 30);
    late String minute;
    late String time;
    late List<String> days;
    Future<void> read({required bool hours24}) => tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(alwaysUse24HourFormat: hours24),
            child: Builder(
              builder: (context) {
                minute = minuteText(context, 16 * 60 + 5);
                time = timeText(context, DateTime(2027, 1, 12, 16, 5).toUtc());
                days = [
                  for (final days in [-2, -1, 0, 1, 2])
                    dayAndTime(
                      context,
                      DateTime(2027, 1, 12 + days, 0, 15).toUtc(),
                      now: now,
                    ),
                ];
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );

    await read(hours24: false);
    expect((minute, time), ('4:05 PM', '4:05 PM'));
    expect(days, [
      'Sun, Jan 10 at 12:15 AM',
      'yesterday at 12:15 AM',
      'today at 12:15 AM',
      'tomorrow at 12:15 AM',
      'Thu, Jan 14 at 12:15 AM',
    ]);
    await read(hours24: true);
    expect((minute, time), ('16:05', '16:05'));
    expect(days[2], 'today at 00:15');
  });
}
