/// A part of a summary: a heading and its points.
class SummarySection {
  const SummarySection({required this.heading, required this.points});

  final String heading;
  final List<String> points;

  Map<String, Object?> toJson() => {'heading': heading, 'points': points};

  /// Reads [toJson]'s output, or the AI's; null if there's nothing in it.
  static SummarySection? fromJson(Object? json) {
    if (json is! Map) return null;
    final heading = json['heading'];
    final points = json['points'];
    final section = SummarySection(
      heading: heading is String ? heading.trim() : '',
      points: [
        if (points is List)
          for (final point in points)
            if (point is String && point.trim().isNotEmpty) point.trim(),
      ],
    );
    return section.heading.isEmpty && section.points.isEmpty ? null : section;
  }
}

/// The AI's summary of a notebook's notes.
class NotebookSummary {
  const NotebookSummary({
    required this.notebookId,
    required this.sections,
    required this.createdAt,
  });

  final String notebookId;
  final List<SummarySection> sections;
  final DateTime createdAt;

  /// [sections] as JSON, to keep.
  List<Object?> sectionsJson() => [
    for (final section in sections) section.toJson(),
  ];

  /// Reads [sectionsJson]'s output, or the AI's, leaving out empty sections.
  static List<SummarySection> sectionsFromJson(Object? json) => [
    if (json is List)
      for (final item in json) ?SummarySection.fromJson(item),
  ];
}
