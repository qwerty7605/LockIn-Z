/// A question or term on the front, its answer on the back.
class Flashcard {
  const Flashcard({
    required this.id,
    required this.notebookId,
    required this.front,
    required this.back,
    required this.due,
    this.schedule,
    required this.createdAt,
  });

  final String id;
  final String notebookId;
  final String front;
  final String back;

  /// When it's next to be reviewed.
  final DateTime due;

  /// What the review scheduler knows of it; null until its first review.
  final Map<String, Object?>? schedule;
  final DateTime createdAt;

  /// Whether it has never been reviewed.
  bool get isNew => schedule == null;

  bool isDue(DateTime now) => !due.isAfter(now);
}

/// How well the answer was remembered, from worst to best.
enum ReviewRating { again, hard, good, easy }
