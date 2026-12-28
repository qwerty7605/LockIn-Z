import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/ai_report.dart';
import '../../core/even.dart';
import '../view_models/study_view_model.dart';
import 'ai_report_sheet.dart';
import 'plan_note.dart';
import 'study_messages.dart';
import 'focus_sheet.dart';

/// A multiple-choice quiz on the notebook's notes.
class QuizTab extends StatelessWidget {
  const QuizTab({super.key, required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    void make() => askThenMake(context, viewModel, StudyMaking.quiz);
    if (viewModel.isMakingQuiz) {
      return Making(
        'Reading your notes and writing a quiz…',
        scanProgress: viewModel.scanProgress,
      );
    }
    final quiz = viewModel.quiz;
    if (quiz == null) {
      return ListView(
        children: [
          if (!viewModel.canUseAi) const AiOffCard(),
          StartCard(
            icon: LucideIcons.listChecks,
            text:
                'The AI writes a multiple-choice quiz on this notebook\'s '
                'notes, and explains each answer.',
            action: 'Make quiz',
            onPressed: viewModel.canMake ? make : null,
          ),
          PlanNote(viewModel: viewModel),
        ],
      );
    }
    if (viewModel.isTakingQuiz) {
      return viewModel.question == null
          ? _Score(viewModel: viewModel)
          : _Question(viewModel: viewModel);
    }
    final theme = Theme.of(context);
    final count = quiz.questions.length;
    final last = quiz.lastScore;
    return ListView(
      children: [
        if (!viewModel.canUseAi) const AiOffCard(),
        Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  count == 1 ? '1 question' : '$count questions',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  last == null
                      ? 'Made '
                            '${MaterialLocalizations.of(context).formatMediumDate(quiz.createdAt.toLocal())}. '
                            'Not taken yet.'
                      : 'Last time you got $last of $count right.',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: viewModel.startQuiz,
                  icon: const Icon(LucideIcons.play),
                  label: Text(last == null ? 'Start quiz' : 'Take it again'),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: viewModel.canMake ? make : null,
              icon: const Icon(LucideIcons.sparkles),
              label: const Text('Make a new quiz'),
            ),
          ),
        ),
        PlanNote(viewModel: viewModel),
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final question = viewModel.question!;
    final count = viewModel.quiz!.questions.length;
    final number = viewModel.questionNumber;
    final chosen = viewModel.chosen;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Question ${number + 1} of $count',
                style: theme.textTheme.labelLarge,
              ),
            ),
            TextButton(
              onPressed: viewModel.closeQuiz,
              child: const Text('Stop'),
            ),
          ],
        ),
        LinearProgressIndicator(value: (number + 1) / count),
        const SizedBox(height: 24),
        Text(question.question, style: theme.textTheme.titleLarge),
        const SizedBox(height: 16),
        for (var choice = 0; choice < question.choices.length; choice++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.all(16),
                backgroundColor: chosen == null
                    ? null
                    : choice == question.answer
                    ? colors.tertiaryContainer
                    : choice == chosen
                    ? colors.errorContainer
                    : null,
                foregroundColor: chosen == null
                    ? null
                    : choice == question.answer
                    ? colors.onTertiaryContainer
                    : choice == chosen
                    ? colors.onErrorContainer
                    : null,
              ),
              onPressed: chosen == null
                  ? () => viewModel.choose(choice)
                  : () {},
              child: Row(
                children: [
                  Expanded(child: Text(question.choices[choice])),
                  if (chosen != null && choice == question.answer)
                    const Icon(LucideIcons.check, semanticLabel: 'Right'),
                  if (chosen == choice && choice != question.answer)
                    const Icon(LucideIcons.x, semanticLabel: 'Wrong'),
                ],
              ),
            ),
          ),
        if (chosen != null) ...[
          const SizedBox(height: 8),
          Text(
            chosen == question.answer ? 'Right!' : 'Not quite.',
            style: theme.textTheme.titleMedium,
          ),
          if (question.explanation.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(question.explanation),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: viewModel.nextQuestion,
              child: Text(number + 1 == count ? 'See score' : 'Next'),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ReportAiButton(
            work: AiWork.question,
            // The answer isn't given away before it's chosen.
            text: [
              question.question,
              for (final (index, choice) in question.choices.indexed)
                '- $choice'
                    '${chosen != null && index == question.answer ? ' (right)' : ''}',
              if (chosen != null) question.explanation,
            ].join('\n'),
          ),
        ),
      ],
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = viewModel.quiz!.questions.length;
    final right = viewModel.rightAnswers;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              right == count ? LucideIcons.trophy : LucideIcons.listChecks,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'You got $right of $count right',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: EvenRow(
                children: [
                  OutlinedButton(
                    onPressed: viewModel.closeQuiz,
                    child: const Text('Done'),
                  ),
                  FilledButton(
                    onPressed: viewModel.startQuiz,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
