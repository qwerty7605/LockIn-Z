import 'package:lockin_z/data/services/reminders.dart';

/// Keeps reminders in memory instead of on the phone.
class FakeReminders implements Reminders {
  final scheduled =
      <
        int,
        ({String title, String body, DateTime at, ReminderChannel channel})
      >{};
  bool exact = true;
  int askedToNotify = 0;

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required ReminderChannel channel,
  }) async {
    scheduled[id] = (title: title, body: body, at: at, channel: channel);
  }

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  @override
  Future<Set<int>> scheduledIds() async => scheduled.keys.toSet();

  @override
  Future<bool> askToNotify() async {
    askedToNotify++;
    return true;
  }

  @override
  Future<bool> canBeExact() async => exact;

  @override
  Future<void> askForExact() async => exact = true;
}
