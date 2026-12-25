import 'package:flutter/foundation.dart';

/// How the user wants to be reminded of what's in the planner.
@immutable
class ReminderPreferences {
  const ReminderPreferences({this.ring = true, this.ringInClass = false});

  /// What [toJson] made, and the usual for what isn't.
  factory ReminderPreferences.fromJson(Object? json) => switch (json) {
    final Map<String, Object?> json => ReminderPreferences(
      ring: json['ring'] != false,
      ringInClass: json['inClass'] == true,
    ),
    _ => const ReminderPreferences(),
  };

  /// Whether new reminders ring like an alarm. Each has its own switch.
  final bool ring;

  /// Whether alarms also ring in the middle of a class or exam, where
  /// they're only notifications otherwise.
  final bool ringInClass;

  Map<String, Object?> toJson() => {'ring': ring, 'inClass': ringInClass};

  ReminderPreferences copyWith({bool? ring, bool? ringInClass}) =>
      ReminderPreferences(
        ring: ring ?? this.ring,
        ringInClass: ringInClass ?? this.ringInClass,
      );

  @override
  bool operator ==(Object other) =>
      other is ReminderPreferences &&
      other.ring == ring &&
      other.ringInClass == ringInClass;

  @override
  int get hashCode => Object.hash(ring, ringInClass);
}
