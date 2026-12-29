import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/domain/models/ai_usage.dart';
import 'package:lockin_z/domain/models/study_plan.dart';

void main() {
  /// About how much of a plan it takes to make something of [pages] pages,
  /// which had 420 tokens each when that was measured.
  double about(int pages, {int cards = 0, int questions = 0}) =>
      aboutTokensFor(
        notes: pages * 420,
        cards: cards,
        questions: questions,
      ).costWith(AiRepository.model)! /
      dollarsOfPdf;

  test('what is told before agrees with the examples of the plans', () {
    for (final (pages, together) in const [
      (20, 0.55),
      (50, 0.97),
      (100, 1.57),
    ]) {
      expect(
        about(pages) + about(pages, cards: 50) + about(pages, questions: 50),
        closeTo(together, together * 0.1),
        reason: '$pages pages',
      );
    }
  });

  test('more notes, cards and questions take more', () {
    expect(about(20), greaterThan(about(10)));
    expect(about(20, cards: 50), greaterThan(about(20, cards: 10)));
    expect(about(20, questions: 50), greaterThan(about(20, questions: 10)));
  });

  test('the shortest notes take next to nothing', () {
    expect(about(0), inExclusiveRange(0, 0.1));
  });
}
