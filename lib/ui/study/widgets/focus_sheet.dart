import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/flashcard.dart';
import '../../../domain/models/quiz.dart';
import '../../../domain/models/study_plan.dart';
import '../../../domain/models/summary.dart';
import '../../core/choice_bar.dart';
import '../../core/layout/window_size.dart';
import '../../core/plan_text.dart';
import '../../core/sheet.dart';
import '../../core/try_or_tell.dart';
import '../../handwriting/widgets/handwriting_sheet.dart';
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
/// happens if the sheet is closed. Handwriting that can't be read yet is asked
/// about before, while nothing is used up.
Future<void> askThenMake(
  BuildContext context,
  StudyViewModel viewModel,
  StudyMaking making,
) async {
  if (await viewModel.hasUnreadHandwriting()) {
    if (!context.mounted) return;
    final canRead = await showHandwritingSheet(
      context,
      why: 'Some of these notes are written by hand. To read them,',
      without: 'Leave them out',
    );
    if (canRead == null) return;
    viewModel.leavesHandwritingOut = !canRead;
  }
  if (!context.mounted) return;
  final asked = await showSheet<_Asked>(
    context,
    builder: (context) => _FocusSheet(viewModel: viewModel, making: making),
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
  const _FocusSheet({required this.viewModel, required this.making});

  final StudyViewModel viewModel;
  final StudyMaking making;

  @override
  State<_FocusSheet> createState() => _FocusSheetState();
}

class _FocusSheetState extends State<_FocusSheet> {
  late final _focus = TextEditingController(
    text: widget.viewModel.lastFocus[widget.making.name],
  );

  /// How many to make, first as many as last time; unused when
  /// [StudyMaking.amounts] is empty.
  late int _amount = switch (widget.viewModel.lastAmount[widget.making.name]) {
    final last? when widget.making.amounts.contains(last) => last,
    _ => widget.making.amounts.firstOrNull ?? 0,
  };

  /// About how long the notes are; null until that's known.
  int? _notes;

  @override
  void initState() {
    super.initState();
    unawaited(_lookAtNotes());
  }

  Future<void> _lookAtNotes() async {
    try {
      final notes = await widget.viewModel.aboutNotes();
      if (mounted) setState(() => _notes = notes);
    } catch (error, stackTrace) {
      // It can be made all the same.
      reportError(error, stackTrace);
    }
  }

  /// About how much of the user's plan this will use, in the PDFs plans are
  /// counted in, once that's known.
  double? get _use {
    final notes = _notes;
    return notes == null
        ? null
        : widget.viewModel.aboutPdfs(
            notes,
            cards: widget.making == StudyMaking.flashcards ? _amount : 0,
            questions: widget.making == StudyMaking.quiz ? _amount : 0,
          );
  }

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
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + coveredBottom(context)),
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
              ChoiceBar(
                choices: {for (final amount in amounts) amount: '$amount'},
                picked: _amount,
                onPicked: (amount) => setState(() => _amount = amount),
              ),
              const SizedBox(height: 4),
              Text(
                'More takes longer to make.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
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
            const SizedBox(height: 16),
            if (widget.viewModel.plans.isOn)
              _Use(plans: widget.viewModel.plans, part: _use),
            Text(
              "Your notes' words are sent to OpenAI for this.",
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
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

/// About how much of the user's plan making something uses: [part], in the
/// PDFs plans are counted in; nothing while that's null.
class _Use extends StatelessWidget {
  const _Use({required this.plans, required this.part});

  final PlansOverview plans;
  final double? part;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget text(double part) => Text(
      aboutUseText(plans, part),
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    return Stack(
      children: [
        // The longest it can say keeps its room, so nothing moves.
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: text(0),
        ),
        if (part case final part?) text(part),
      ],
    );
  }
}
