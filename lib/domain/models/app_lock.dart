import 'package:flutter/foundation.dart';

/// Whether the user has the app locked, so that it asks for the phone's own
/// fingerprint, face or PIN, and when it asks.
@immutable
class AppLock {
  const AppLock({
    this.isOn = false,
    this.after = const Duration(minutes: 1),
    this.hidesNotes = true,
  });

  /// Reads what [toJson] wrote. What isn't right is as it is at first.
  factory AppLock.fromJson(Object? json) {
    if (json is! Map) return const AppLock();
    const first = AppLock();
    return AppLock(
      isOn: json['on'] == true,
      after: times.firstWhere(
        (time) => time.inSeconds == json['after'],
        orElse: () => first.after,
      ),
      hidesNotes: json['hides'] != false,
    );
  }

  /// What the user can pick for [after].
  static const times = [
    Duration.zero,
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(minutes: 30),
  ];

  final bool isOn;

  /// How long the user can be away from the app without it asking when they
  /// come back.
  final Duration after;

  /// Whether the phone's list of recent apps shows nothing of what's open in
  /// the app, while [isOn].
  final bool hidesNotes;

  AppLock copyWith({bool? isOn, Duration? after, bool? hidesNotes}) => AppLock(
    isOn: isOn ?? this.isOn,
    after: after ?? this.after,
    hidesNotes: hidesNotes ?? this.hidesNotes,
  );

  Map<String, Object?> toJson() => {
    'on': isOn,
    'after': after.inSeconds,
    'hides': hidesNotes,
  };

  @override
  bool operator ==(Object other) =>
      other is AppLock &&
      other.isOn == isOn &&
      other.after == after &&
      other.hidesNotes == hidesNotes;

  @override
  int get hashCode => Object.hash(isOn, after, hidesNotes);
}
