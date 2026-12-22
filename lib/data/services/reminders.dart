import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notifications the phone shows at a set time, even with the app closed.
/// Tests use a fake.
abstract interface class Reminders {
  factory Reminders() = _PhoneReminders;

  /// Shows [title] and [body] at [at]. A reminder with the same [id]
  /// replaces it. [channel] groups them in the phone's settings.
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required ReminderChannel channel,
  });

  Future<void> cancel(int id);

  /// The IDs of the reminders still to come.
  Future<Set<int>> scheduledIds();

  /// Asks the user to allow notifications, if the phone needs that.
  /// Returns whether they're allowed.
  Future<bool> askToNotify();

  /// Whether reminders come at the exact minute, rather than a few minutes
  /// late when the phone saves power.
  Future<bool> canBeExact();

  /// Opens the phone's setting that allows exact times.
  Future<void> askForExact();
}

/// A kind of reminder, which the phone's settings show by [name]. Android
/// fixes a kind's sound once it's first used, so each sound needs a kind.
class ReminderChannel {
  const ReminderChannel(this.id, this.name, {this.sound, this.silent = false});

  static const planner = ReminderChannel('planner', 'Planner reminders');
  static const studyTimer = ReminderChannel('study_timer', 'Study timer');

  final String id;
  final String name;

  /// The name of the app's own sound file it plays, among the Android
  /// app's raw resources; null plays the phone's notification sound.
  final String? sound;

  /// Whether it makes no sound at all.
  final bool silent;

  @override
  bool operator ==(Object other) =>
      other is ReminderChannel &&
      other.id == id &&
      other.name == name &&
      other.sound == sound &&
      other.silent == silent;

  @override
  int get hashCode => Object.hash(id, name, sound, silent);

  @override
  String toString() => 'ReminderChannel($id)';
}

class _PhoneReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> get _initialized => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_reminder'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required ReminderChannel channel,
  }) async {
    await _initialized;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      // The moment is what counts; UTC needs no time zone data.
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          importance: Importance.high,
          priority: Priority.high,
          playSound: !channel.silent,
          sound: switch (channel.sound) {
            final sound? => RawResourceAndroidNotificationSound(sound),
            null => null,
          },
        ),
        iOS: DarwinNotificationDetails(presentSound: !channel.silent),
      ),
      androidScheduleMode: await canBeExact()
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await _initialized;
    await _plugin.cancel(id: id);
  }

  @override
  Future<Set<int>> scheduledIds() async {
    await _initialized;
    return {
      for (final request in await _plugin.pendingNotificationRequests())
        request.id,
    };
  }

  @override
  Future<bool> askToNotify() async {
    await _initialized;
    if (_android case final android?) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<bool> canBeExact() async =>
      await _android?.canScheduleExactNotifications() ?? true;

  @override
  Future<void> askForExact() async {
    await _initialized;
    await _android?.requestExactAlarmsPermission();
  }
}
