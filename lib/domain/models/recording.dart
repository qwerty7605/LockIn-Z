/// Audio recorded in a notebook. Ink drawn while it recorded replays with
/// it: a stroke started t after [startedAt] was written t into the
/// recording.
class Recording {
  const Recording({
    required this.id,
    required this.notebookId,
    required this.startedAt,
    this.duration,
  });

  final String id;
  final String notebookId;

  /// When recording began, in UTC.
  final DateTime startedAt;

  /// How long it is. Null while it records, and after it was cut off until
  /// the app finishes it.
  final Duration? duration;
}

/// Why a recording in progress gets no sound.
enum NoSoundReason {
  /// A call is on, in the phone app or another one. Only the call gets the
  /// microphone then.
  call,

  /// Not known, such as another app using the microphone, or the microphone
  /// turned off for every app.
  unknown,
}
