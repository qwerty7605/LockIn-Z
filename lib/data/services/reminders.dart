import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notifications the phone shows at a set time, even with the app closed.
/// Tests use a fake.
abstract interface class Reminders {
  factory Reminders() = _PhoneReminders;

  /// Shows [title] and [body] at [at]. A reminder with the same [id]
  /// replaces it. [channel] groups them in the phone's settings. Tapping it
  /// opens the app at [leadsTo], or where the user left it. It goes away by
  /// itself after [goesAfter].
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required ReminderChannel channel,
    ReminderPlace? leadsTo,
    Duration? goesAfter,
  });

  Future<void> cancel(int id);

  /// The IDs of the reminders still to come.
  Future<Set<int>> scheduledIds();

  /// Where the reminder leads that the user tapped, each time they tap one:
  /// first the one that opened the app, if one did.
  Stream<ReminderPlace> get opened;

  /// Asks the user to allow notifications, if the phone needs that.
  /// Returns whether they're allowed.
  Future<bool> askToNotify();

  /// Whether the phone shows this app's notifications.
  Future<bool> mayNotify();

  /// Whether reminders come at the exact minute, rather than a few minutes
  /// late when the phone saves power.
  Future<bool> canBeExact();

  /// Opens the phone's setting that allows exact times.
  Future<void> askForExact();
}

/// Where a tapped reminder can lead in the app. What another app may say
/// instead leads nowhere.
enum ReminderPlace {
  /// The flashcards that are due.
  flashcards,
}

/// A kind of reminder, which the phone's settings show by [name]. Android
/// fixes a kind's sound once it's first used, so each sound needs a kind.
class ReminderChannel {
  const ReminderChannel(this.id, this.name, {this.sound, this.silent = false});

  static const planner = ReminderChannel('planner', 'Planner reminders');
  static const studyTimer = ReminderChannel('study_timer', 'Study timer');
  static const flashcards = ReminderChannel(
    'flashcards',
    'Flashcards to review',
  );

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

  /// Android's word on which reminder was tapped, from OpenedReminder.kt:
  /// MainActivity.kt keeps the message that says so from everything else.
  static const _tapped = MethodChannel('lockin_z/opened_reminder');

  late final _opened = StreamController<ReminderPlace>(onListen: _listen);

  Future<void> get _initialized => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_reminder'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
    onDidReceiveNotificationResponse: (response) => _open(response.payload),
  );

  @override
  Stream<ReminderPlace> get opened => _opened.stream;

  Future<void> _listen() async {
    if (Platform.isAndroid) {
      Future<void> take() async =>
          _open(await _tapped.invokeMethod<String>('take'));
      _tapped.setMethodCallHandler((_) => take());
      await take();
      return;
    }
    await _initialized;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _open(launch?.notificationResponse?.payload);
    }
  }

  void _open(String? place) {
    if (ReminderPlace.values.asNameMap()[place] case final place?) {
      _opened.add(place);
    }
  }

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
    ReminderPlace? leadsTo,
    Duration? goesAfter,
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
          timeoutAfter: goesAfter?.inMilliseconds,
        ),
        iOS: DarwinNotificationDetails(presentSound: !channel.silent),
      ),
      androidScheduleMode: await canBeExact()
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: leadsTo?.name,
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
  Future<bool> mayNotify() async {
    await _initialized;
    if (_android case final android?) {
      return await android.areNotificationsEnabled() ?? false;
    }
    return (await _ios?.checkPermissions())?.isAlertEnabled ?? false;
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
