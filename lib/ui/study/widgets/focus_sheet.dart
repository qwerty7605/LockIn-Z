import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/flashcard.dart';
import '../../../domain/models/quiz.dart';
import '../../../domain/models/summary.dart';
import '../view_models/study_view_model.dart';
import 'study_messages.dart';

/// What the AI can make from the notes, with what to ask about it.
enum StudyMaking {
  summary('Make a summary', [
    'Only the main definitions',
    'In simple words',
    'What will likely be on the exam',
    'Short, one page',
  ]),
  flashcards(
    'Make flashcards',
    [
      'Key terms and definitions',
      'Dates, names and places',
      'Formulas and how to use them',
      'Harder questions',
    ],
    amounts: [
      StudyRepository.flashcardsAtOnce,
      30,
      StudyRepository.maxFlashcardsAtOnce,
    ],
    unit: 'cards',
  ),
  quiz(
    'Make a quiz',
    [
      'Like a real exam',
      'Easier questions',
      'Harder questions',
      'Questions that need thinking, not memory',
    ],
    amounts: [
      StudyRepository.quizLength,
      20,
      30,
      StudyRepository.maxQuizLength,
    ],
    unit: 'questions',
  );

  const StudyMaking(
    this.title,
    this.ideas, {
    this.amounts = const [],
    this.unit = '',
  });

  final String title;

  /// Requests to tap in, as a start.
  final List<String> ideas;

  /// How many it can make at once, to pick from, the usual one first;
  /// empty when there's nothing to pick.
  final List<int> amounts;

  /// What [amounts] count, such as "questions".
  final String unit;
}

/// What the student asked for: what to focus on, and how many when they
/// can pick.
typedef _Asked = ({String focus, int? amount});

/// Asks what the AI should focus on, then has it make [making]. Nothing
/// happens if the sheet is closed.
Future<void> askThenMake(
  BuildContext context,
  StudyViewModel viewModel,
  StudyMaking making,
) async {
  final asked = await showModalBottomSheet<_Asked>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _FocusSheet(
      making: making,
      last: viewModel.lastFocus[making.name] ?? '',
      lastAmount: viewModel.lastAmount[making.name],
    ),
  );
  if (asked == null || !context.mounted) return;
  viewModel.lastFocus[making.name] = asked.focus;
  final amount = asked.amount;
  if (amount != null) viewModel.lastAmount[making.name] = amount;
  final focus = asked.focus.trim().isEmpty ? null : asked.focus;
  await switch (making) {
    StudyMaking.summary => makeWithAi<NotebookSummary>(
      context,
      viewModel,
      () => viewModel.makeSummary(focus: focus),
    ),
    StudyMaking.flashcards => makeWithAi<List<Flashcard>>(
      context,
      viewModel,
      () => viewModel.makeFlashcards(
        focus: focus,
        count: amount ?? StudyRepository.flashcardsAtOnce,
      ),
    ),
    StudyMaking.quiz => makeWithAi<Quiz>(
      context,
      viewModel,
      () => viewModel.makeQuiz(
        focus: focus,
        count: amount ?? StudyRepository.quizLength,
      ),
    ),
  };
}

class _FocusSheet extends StatefulWidget {
  const _FocusSheet({
    required this.making,
    required this.last,
    this.lastAmount,
  });

  final StudyMaking making;
  final String last;

  /// How many were asked for last time, if [making] can be counted.
  final int? lastAmount;

  @override
  State<_FocusSheet> createState() => _FocusSheetState();
}

class _FocusSheetState extends State<_FocusSheet> {
  late final _focus = TextEditingController(text: widget.last);

  /// How many to make; unused when [StudyMaking.amounts] is empty.
  late int _amount = switch (widget.making.amounts) {
    [] => 0,
    final amounts when amounts.contains(widget.lastAmount) =>
      widget.lastAmount!,
    [final usual, ...] => usual,
  };

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amounts = widget.making.amounts;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.making.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Tell the AI what you want, or leave it empty to cover all '
              'the notes.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (amounts.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'How many ${widget.making.unit}',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: [
                  for (final amount in amounts)
                    ButtonSegment(value: amount, label: Text('$amount')),
                ],
                selected: {_amount},
                showSelectedIcon: false,
                onSelectionChanged: (picked) =>
                    setState(() => _amount = picked.single),
              ),
              if (_amount > amounts.first) ...[
                const SizedBox(height: 4),
                Text(
                  'More takes longer to make.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _focus,
              minLines: 2,
              maxLines: 5,
              maxLength: StudyRepository.maxFocusLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What should it focus on? (optional)',
                hintText:
                    'For example: only chapter 3, photosynthesis, in '
                    'simple words',
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final idea in widget.making.ideas)
                  ActionChip(
                    label: Text(idea),
                    onPressed: () => setState(() {
                      final now = _focus.text.trim();
                      _focus.text = now.isEmpty ? idea : '$now. $idea';
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop<_Asked>((
                    focus: _focus.text,
                    amount: amounts.isEmpty ? null : _amount,
                  )),
                  icon: const Icon(LucideIcons.sparkles),
                  label: const Text('Make it'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
