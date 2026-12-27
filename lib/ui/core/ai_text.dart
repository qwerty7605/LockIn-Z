import '../../data/repositories/ai_repository.dart';

/// What to tell the user when the AI couldn't answer.
String aiProblemText(AiException error) => switch (error.problem) {
  AiProblem.noServer =>
    "Study tools aren't switched on in this copy of the "
        'app.',
  AiProblem.serverKey =>
    "The study tools' OpenAI key isn't working. Try again later.",
  AiProblem.noCredit =>
    'The study tools have run out of OpenAI credit for now. Try again '
        'later.',
  AiProblem.busy => 'OpenAI is busy right now. Try again in a minute.',
  AiProblem.dayLimit =>
    "The study tools have reached today's limit. Try again tomorrow.",
  AiProblem.monthLimit =>
    "The study tools have reached this month's limit. They'll work again "
        'next month.',
  AiProblem.needsPlan => 'The study tools need a plan. Pick one first.',
  AiProblem.planEnded => 'Your plan has ended.',
  AiProblem.trialUsed => "You've used all your free PDFs.",
  AiProblem.usedUp => "You've used all the PDFs you have for now.",
  AiProblem.oneAtATime =>
    'Something else is still being made with what you have left. Try again '
        "when that's done.",
  AiProblem.tooManyTrials =>
    'Too many people here started their free PDFs today. Try again '
        'tomorrow, or on another internet connection.',
  AiProblem.notesTooLong =>
    'These notes are too long for the AI. Pick fewer pages.',
  AiProblem.unknownModel =>
    "The study tools' AI model isn't available right now. Try again later.",
  AiProblem.offline =>
    "You're offline. Connect to the internet, then try again.",
  AiProblem.slow => 'OpenAI took too long to answer. Try again.',
  AiProblem.refused => "The AI wouldn't answer this.",
  AiProblem.tooLong =>
    'The answer was too long for the AI to finish. Try asking for less.',
  AiProblem.failed =>
    'Something went wrong${error.detail == null ? '' : ': ${error.detail}'}',
};

/// [count] with commas between thousands, like 12,345.
String countText(int count) {
  final digits = count.abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\d(?=(\d{3})+$)'),
    (match) => '${match[0]},',
  );
  return count < 0 ? '-$grouped' : grouped;
}

/// [dollars] as money: to the cent from a dollar on, and to a hundredth of
/// a cent below that, where costs of notes are.
String dollarText(double dollars) =>
    '\$${dollars.toStringAsFixed(dollars >= 1 ? 2 : 4)}';
