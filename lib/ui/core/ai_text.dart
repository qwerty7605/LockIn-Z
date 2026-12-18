import '../../data/repositories/ai_repository.dart';

/// What to tell the user when the AI couldn't answer.
String aiProblemText(AiException error) => switch (error.problem) {
  AiProblem.noKey => 'Add your OpenAI key first, in AI settings.',
  AiProblem.badKey =>
    "OpenAI didn't accept the key. Check that it was copied whole and "
        "hasn't been deleted.",
  AiProblem.noCredit =>
    'Your OpenAI account is out of credit, or reached its spending limit. '
        'Add credit at platform.openai.com.',
  AiProblem.busy => 'OpenAI is busy right now. Try again in a minute.',
  AiProblem.unknownModel =>
    "OpenAI doesn't have that model, or your key can't use it. Pick another "
        'one in AI settings.',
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
