import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/ui/core/ai_text.dart';

void main() {
  // As OpenAI writes it.
  const detail =
      'You exceeded your current quota, please check your plan and billing '
      'details. HTTP 429, model gpt-6-luna';

  test("users aren't told what only the developer can do something about", () {
    for (final problem in AiProblem.values) {
      final text = aiProblemText(AiException(problem, detail: detail));
      expect(text.trim(), isNotEmpty, reason: '$problem');
      expect(
        text,
        isNot(
          matches(
            RegExp(
              r'OpenAI|ChatGPT|gpt|credit|quota|billing|\bkeys?\b|model|HTTP|'
              r'token|\$|Only you',
              caseSensitive: false,
            ),
          ),
        ),
        reason: '$problem',
      );
    }
  });

  test('the developer is told what is behind it as well', () {
    String told(AiProblem problem, [String? detail]) =>
        aiProblemText(AiException(problem, detail: detail), withCause: true);

    expect(
      told(AiProblem.noCredit, detail),
      "Study guides aren't working right now. Try again later.\n"
      'Only you see this: the OpenAI credit has run out.',
    );
    expect(told(AiProblem.serverKey), contains('key on the server'));
    expect(told(AiProblem.unknownModel), contains('no such AI model'));
    expect(
      told(AiProblem.busy, 'HTTP 503'),
      'The AI is busy right now. Try again in a minute.\n'
      'Only you see this: the answer was "HTTP 503".',
    );
    expect(
      told(AiProblem.failed, 'Unreadable answer'),
      'Something went wrong. Try again.\n'
      'Only you see this: the answer was "Unreadable answer".',
    );
    expect(told(AiProblem.failed), 'Something went wrong. Try again.');
    // There's no more to it.
    expect(
      told(AiProblem.offline, 'No address'),
      "You're offline. Connect to the internet, then try again.",
    );
  });
}
