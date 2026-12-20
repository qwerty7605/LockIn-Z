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
  flashcards('Make flashcards', [
    'Key terms and definitions',
    'Dates, names and places',
    'Formulas and how to use them',
    'Harder questions',
  ]),
  quiz('Make a quiz', [
    'Like a real exam',
    'Easier questions',
    'Harder questions',
    'Questions that need thinking, not memory',
  ]);

  const StudyMaking(this.title, this.ideas);

  final String title;

  /// Requests to tap in, as a start.
  final List<String> ideas;
}

/// Asks what the AI should focus on, then has it make [making]. Nothing
/// happens if the sheet is closed.
Future<void> askThenMake(
  BuildContext context,
  StudyViewModel viewModel,
  StudyMaking making,
) async {
  final focus = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _FocusSheet(
      making: making,
      last: viewModel.lastFocus[making.name] ?? '',
    ),
  );
  if (focus == null || !context.mounted) return;
  viewModel.lastFocus[making.name] = focus;
  final asked = focus.trim().isEmpty ? null : focus;
  await switch (making) {
    StudyMaking.summary => makeWithAi<NotebookSummary>(
      context,
      viewModel,
      () => viewModel.makeSummary(focus: asked),
    ),
    StudyMaking.flashcards => makeWithAi<List<Flashcard>>(
      context,
      viewModel,
      () => viewModel.makeFlashcards(focus: asked),
    ),
    StudyMaking.quiz => makeWithAi<Quiz>(
      context,
      viewModel,
      () => viewModel.makeQuiz(focus: asked),
    ),
  };
}

class _FocusSheet extends StatefulWidget {
  const _FocusSheet({required this.making, required this.last});

  final StudyMaking making;
  final String last;

  @override
  State<_FocusSheet> createState() => _FocusSheetState();
}

class _FocusSheetState extends State<_FocusSheet> {
  late final _focus = TextEditingController(text: widget.last);

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                  onPressed: () => Navigator.of(context).pop(_focus.text),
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
