import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/flashcard.dart';
import '../../../domain/models/notebook_text.dart';
import '../../../domain/models/quiz.dart';
import '../../../domain/models/study_plan.dart';
import '../../../domain/models/summary.dart';
import '../../core/choice_bar.dart';
import '../../core/even.dart';
import '../../core/layout/window_size.dart';
import '../../core/plan_text.dart';
import '../../core/problem_text.dart';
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

/// What the student asked for: what to focus on, which pages unless it's all
/// of them, and how many when they can pick.
typedef _Asked = ({String focus, PageRange? pages, int? amount});

/// Asks which pages to use and what the AI should focus on, then has it make
/// [making]. Nothing happens if the sheet is closed. Handwriting that can't be
/// read yet is asked about before, while nothing is used up.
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
  final (:count, :hasPdf) = await viewModel.pages();
  if (!context.mounted) return;
  final asked = await showSheet<_Asked>(
    context,
    builder: (context) => _FocusSheet(
      viewModel: viewModel,
      making: making,
      pageCount: count,
      hasPdf: hasPdf,
    ),
  );
  if (asked == null || !context.mounted) return;
  viewModel.lastFocus[making.name] = asked.focus;
  final _Asked(:pages, :amount) = asked;
  viewModel.lastPages = pages;
  if (amount != null) viewModel.lastAmount[making.name] = amount;
  final focus = asked.focus.trim().isEmpty ? null : asked.focus;
  await switch (making) {
    StudyMaking.summary => makeWithAi<NotebookSummary>(
      context,
      viewModel,
      () => viewModel.makeSummary(focus: focus, pages: pages),
    ),
    StudyMaking.flashcards => makeWithAi<List<Flashcard>>(
      context,
      viewModel,
      () => viewModel.makeFlashcards(
        focus: focus,
        pages: pages,
        count: amount ?? StudyRepository.flashcardsAtOnce,
      ),
    ),
    StudyMaking.quiz => makeWithAi<Quiz>(
      context,
      viewModel,
      () => viewModel.makeQuiz(
        focus: focus,
        pages: pages,
        count: amount ?? StudyRepository.quizLength,
      ),
    ),
  };
}

class _FocusSheet extends StatefulWidget {
  const _FocusSheet({
    required this.viewModel,
    required this.making,
    required this.pageCount,
    required this.hasPdf,
  });

  final StudyViewModel viewModel;
  final StudyMaking making;
  final int pageCount;

  /// Whether some pages are a PDF's, which may have numbers of their own.
  final bool hasPdf;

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

  /// All the notebook's pages; one if it's gone, which then has no words.
  late final PageRange _all = (first: 1, last: math.max(1, widget.pageCount));

  /// The pages to start from: last time's, if the notebook still has those.
  late final _before = switch (widget.viewModel.lastPages) {
    final pages? when pages.last <= _all.last => pages,
    _ => _all,
  };
  late final _first = TextEditingController(text: '${_before.first}');
  late final _last = TextEditingController(text: '${_before.last}');

  /// How much there is to read on each page; null until that's known.
  NotesSize? _size;

  @override
  void initState() {
    super.initState();
    unawaited(_lookAtNotes());
  }

  Future<void> _lookAtNotes() async {
    try {
      final size = await widget.viewModel.sizeOfNotes();
      if (mounted) setState(() => _size = size);
    } catch (error, stackTrace) {
      // It can be made all the same.
      reportError(error, stackTrace);
    }
  }

  /// What's wrong with the pages typed, in words; null if nothing is.
  String? get _problem {
    final (first, last) = (int.tryParse(_first.text), int.tryParse(_last.text));
    if (first == null || last == null || !_all.has(first) || !_all.has(last)) {
      return 'Type page numbers from 1 to ${_all.last}.';
    }
    return first > last ? 'Page $first comes after page $last.' : null;
  }

  /// The pages typed; null while there are no such pages.
  PageRange? get _pages => _problem != null
      ? null
      : (first: int.parse(_first.text), last: int.parse(_last.text));

  /// About how much of the user's plan this will use, in the PDFs plans are
  /// counted in, once that's known.
  double? get _use {
    final (size, pages) = (_size, _pages);
    return size == null || pages == null
        ? null
        : widget.viewModel.aboutPdfs(
            size.tokens(pages),
            cards: widget.making == StudyMaking.flashcards ? _amount : 0,
            questions: widget.making == StudyMaking.quiz ? _amount : 0,
          );
  }

  @override
  void dispose() {
    _focus.dispose();
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  Widget _pageField(
    TextEditingController page,
    String label,
    TextInputAction action,
  ) => TextField(
    controller: page,
    keyboardType: TextInputType.number,
    textInputAction: action,
    // The number that's there makes room for another one.
    selectAllOnFocus: true,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter('${_all.last}'.length),
    ],
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => setState(() {}),
  );

  /// What to know about the pages typed.
  Widget _aboutPages(ThemeData theme) {
    final small = theme.textTheme.bodySmall;
    final about = Text(
      'This notebook has ${_all.last} pages.'
      "${widget.hasPdf ? " A book's printed page numbers can differ." : ''}",
      style: small?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
    final pages = _pages;
    final stop = pages == null ? null : _size?.stopsAt(pages);
    if (pages != null && stop == null) return about;
    return _KeepsRoom(
      of: about,
      child: pages == null
          ? ProblemText(_problem!)
          : Text(
              "That's more than the AI reads at once: it would stop at about "
              'page $stop. Choose fewer pages.',
              style: small?.copyWith(color: theme.colorScheme.onSurface),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final amounts = widget.making.amounts;
    final pages = _pages;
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
              'It covers all ${_all.last > 1 ? 'of these pages' : 'the notes'}, '
              'unless you say what to focus on.',
              style: quiet,
            ),
            if (_all.last > 1) ...[
              const SizedBox(height: 16),
              EvenRow.fields(
                children: [
                  _pageField(_first, 'From page', TextInputAction.next),
                  _pageField(_last, 'To page', TextInputAction.done),
                ],
              ),
              const SizedBox(height: 4),
              _aboutPages(theme),
            ],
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
                hintText: 'For example: photosynthesis, in simple words',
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
            if (switch (widget.making) {
              StudyMaking.summary => widget.viewModel.summary != null,
              StudyMaking.quiz => widget.viewModel.quiz != null,
              StudyMaking.flashcards => false,
            })
              Text(
                'The new ${widget.making.name} takes the place of the one '
                'you have.',
                style: quiet,
              ),
            Text(
              pages == _all
                  ? "Your notes' words are sent to OpenAI for this."
                  : 'The words on these pages are sent to OpenAI for this.',
              style: quiet,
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
                  onPressed: pages == null
                      ? null
                      : () => Navigator.of(context).pop<_Asked>((
                          focus: _focus.text,
                          pages: pages == _all ? null : pages,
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
    return _KeepsRoom(
      // The longest it can say.
      of: text(0),
      child: part == null ? null : text(part!),
    );
  }
}

/// Shows [child], if any, with at least the room [of] takes, so nothing moves
/// when something shorter is said, or nothing.
class _KeepsRoom extends StatelessWidget {
  const _KeepsRoom({required this.of, required this.child});

  final Widget of;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Visibility(
        visible: false,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: of,
      ),
      ?child,
    ],
  );
}
