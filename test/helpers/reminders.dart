import 'dart:async';

import 'package:lockin_z/data/services/reminders.dart';
import 'package:lockin_z/domain/models/reminder_place.dart';

/// Keeps reminders in memory instead of on the phone.
class FakeReminders implements Reminders {
  final scheduled =
      <
        int,
        ({String title, String body, DateTime at, ReminderChannel channel})
      >{};

  /// Where each of [scheduled] leads, and when it goes away by itself.
  final leadsTo = <int, ReminderPlace?>{};
  final goesAfter = <int, Duration?>{};

  /// How many times one was set, or taken away.
  int changes = 0;
  bool exact = true;
  int askedToNotify = 0;

  /// Whether the phone shows notifications, and whether the user lets it
  /// when asked.
  bool allowed = true;
  bool allowsWhenAsked = true;

  /// Taps on reminders, and the one that opened the app, if one did.
  final taps = StreamController<ReminderPlace>.broadcast();
  ReminderPlace? openedWith;

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required ReminderChannel channel,
    ReminderPlace? leadsTo,
    Duration? goesAfter,
  }) async {
    changes++;
    scheduled[id] = (title: title, body: body, at: at, channel: channel);
    this.leadsTo[id] = leadsTo;
    this.goesAfter[id] = goesAfter;
  }

  @override
  Future<void> cancel(int id) async {
    changes++;
    cancelled.add(id);
    scheduled.remove(id);
  }

  /// The IDs taken away, also of those that had shown already.
  final cancelled = <int>[];

  @override
  Stream<ReminderPlace> get opened => Stream.multi((listener) {
    if (openedWith case final place?) listener.add(place);
    openedWith = null;
    final later = taps.stream.listen(listener.add);
    listener.onCancel = later.cancel;
  });

  @override
  Future<Set<int>> scheduledIds() async => scheduled.keys.toSet();

  @override
  Future<bool> askToNotify() async {
    askedToNotify++;
    return allowed = allowed || allowsWhenAsked;
  }

  @override
  Future<bool> mayNotify() async => allowed;

  @override
  Future<bool> canBeExact() async => exact;

  @override
  Future<void> askForExact() async => exact = true;
}
