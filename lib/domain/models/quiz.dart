/// A multiple-choice question.
class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.choices,
    required this.answer,
    required this.explanation,
  });

  final String question;
  final List<String> choices;

  /// Which of [choices] is right.
  final int answer;

  /// Why the answer is right.
  final String explanation;

  Map<String, Object?> toJson() => {
    'question': question,
    'choices': choices,
    'answer': answer,
    'explanation': explanation,
  };

  /// Reads [toJson]'s output; null unless it's a question with two choices
  /// or more and a right one.
  static QuizQuestion? fromJson(Object? json) {
    if (json is! Map) return null;
    final question = json['question'];
    final choices = json['choices'];
    final answer = json['answer'];
    final explanation = json['explanation'];
    if (question is! String || question.trim().isEmpty) return null;
    if (choices is! List || choices.length < 2) return null;
    if (choices.any((choice) => choice is! String || choice.trim().isEmpty)) {
      return null;
    }
    if (answer is! int || answer < 0 || answer >= choices.length) return null;
    return QuizQuestion(
      question: question.trim(),
      choices: [for (final choice in choices) (choice as String).trim()],
      answer: answer,
      explanation: explanation is String ? explanation.trim() : '',
    );
  }
}

/// The AI's quiz on a notebook's notes.
class Quiz {
  const Quiz({
    required this.notebookId,
    required this.questions,
    required this.createdAt,
    this.lastScore,
  });

  final String notebookId;
  final List<QuizQuestion> questions;
  final DateTime createdAt;

  /// How many were answered right the last time; null if not taken yet.
  final int? lastScore;

  static List<QuizQuestion> questionsFromJson(Object? json) => [
    if (json is List)
      for (final item in json) ?QuizQuestion.fromJson(item),
  ];
}
