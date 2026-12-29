import '../../data/repositories/ai_repository.dart';

/// What to tell the user when the AI couldn't answer. What only the developer
/// can do something about, such as credit that ran out, is just told as not
/// working right now, unless it's [withCause], for the developer's own copy.
String aiProblemText(AiException error, {bool withCause = false}) => [
  _aiProblemText(error.problem),
  if (withCause)
    if (_cause(error) case final cause?) onlyYouText(cause),
].join('\n');

/// Tells [text] as something only the developer's own copy says.
String onlyYouText(String text) => 'Only you see this: $text';

String _aiProblemText(AiProblem problem) => switch (problem) {
  AiProblem.noServer =>
    "Study guides aren't switched on in this copy of the "
        'app.',
  AiProblem.serverKey || AiProblem.noCredit || AiProblem.unknownModel =>
    "Study guides aren't working right now. Try again later.",
  AiProblem.busy => 'The AI is busy right now. Try again in a minute.',
  AiProblem.dayLimit =>
    "Study guides have reached today's limit. Try again tomorrow.",
  AiProblem.monthLimit =>
    "Study guides have reached this month's limit. They'll work again "
        'next month.',
  AiProblem.needsPlan => 'Study guides need a plan. Pick one first.',
  AiProblem.planEnded => 'Your plan has ended.',
  AiProblem.trialUsed => "You've used 100% of your free try.",
  AiProblem.usedUp => "You've used 100% of your plan for now.",
  AiProblem.oneAtATime =>
    'Something else is still being made with what you have left. Try again '
        "when that's done.",
  AiProblem.tooManyTrials =>
    'Too many people here started their free try today. Try again '
        'tomorrow, or on another internet connection.',
  AiProblem.notesTooLong =>
    'These notes are too long for the AI. Pick fewer pages.',
  AiProblem.offline =>
    "You're offline. Connect to the internet, then try again.",
  AiProblem.slow => 'The AI took too long to answer. Try again.',
  AiProblem.refused => "The AI wouldn't answer this.",
  AiProblem.tooLong =>
    'The answer was too long for the AI to finish. Try asking for less.',
  AiProblem.nothingNew =>
    'The AI found nothing new in these notes. Pick other pages, or add to '
        'your notes first.',
  AiProblem.failed => 'Something went wrong. Try again.',
};

/// What's behind [error], if there's more to it than the user is told.
String? _cause(AiException error) => switch (error.problem) {
  AiProblem.serverKey => "OpenAI doesn't take the key on the server.",
  AiProblem.noCredit => 'the OpenAI credit has run out.',
  AiProblem.unknownModel => 'the server or OpenAI has no such AI model.',
  AiProblem.busy || AiProblem.failed => switch (error.detail) {
    null => null,
    final detail => 'the answer was "$detail".',
  },
  _ => null,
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
