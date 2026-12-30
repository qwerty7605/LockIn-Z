/// What's remembered about the notebook to try things in.
class PracticeState {
  const PracticeState({this.isDue = false, this.notebookId});

  /// Whether the app is new, and the notebook still has to be put in its
  /// list.
  final bool isDue;

  /// The last one that was made; null if there never was one.
  final String? notebookId;

  Map<String, Object?> toJson() => {
    if (isDue) 'due': true,
    'notebook': ?notebookId,
  };

  factory PracticeState.fromJson(Object? json) => switch (json) {
    {'notebook': final String id} => PracticeState(notebookId: id),
    {'due': true} => const PracticeState(isDue: true),
    _ => const PracticeState(),
  };
}
