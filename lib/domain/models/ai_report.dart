import 'outside_text.dart';

/// What the AI made that someone reports.
enum AiWork {
  summary('summary', 'Report this summary'),
  flashcard('flashcard', 'Report this flashcard'),
  question('question', 'Report this question');

  const AiWork(this.name, this.report);

  /// As shown, and as the server knows it.
  final String name;

  /// What the button to report it says.
  final String report;
}

/// What's wrong with it.
enum AiFault {
  wrong('Wrong or misleading'),
  harmful('Harmful or dangerous'),
  offensive('Offensive'),
  other('Something else');

  const AiFault(this.text);

  final String text;
}

/// A report of what the AI wrote, which Google Play asks apps to let users
/// send. It's all the server gets: see `server/ai/src/ai_reports.js`.
class AiReport {
  AiReport({
    required this.work,
    required this.fault,
    required String text,
    String words = '',
  }) : text = firstPart(text.trim(), mostText),
       words = firstPart(words.trim(), mostWords);

  /// The most letters the server takes of each.
  static const mostText = 4000;
  static const mostWords = 500;

  final AiWork work;
  final AiFault fault;

  /// What the AI wrote.
  final String text;

  /// What the user adds.
  final String words;

  Map<String, Object?> toJson() => {
    'what': work.name,
    'why': fault.name,
    'text': text,
    'words': words,
  };

  /// The same for an email.
  @override
  String toString() => [
    'The AI wrote a ${work.name} that is: ${fault.text.toLowerCase()}.',
    if (words.isNotEmpty) words,
    'What it wrote:\n$text',
  ].join('\n\n');
}
