import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/flashcard.dart';
import '../../core/even.dart';
import '../../core/problem_text.dart';
import '../../core/unsaved_form.dart';
import '../../flashcards/widgets/flashcard_reminder.dart';
import '../view_models/card_review.dart';
import '../view_models/study_view_model.dart';
import 'plan_note.dart';
import 'review_screen.dart';
import 'study_messages.dart';
import 'wait_text.dart';
import 'focus_sheet.dart';

/// The notebook's flashcards: making, writing and reviewing them.
class FlashcardsTab extends StatelessWidget {
  const FlashcardsTab({super.key, required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    void make() => askThenMake(context, viewModel, StudyMaking.flashcards);
    if (viewModel.isMakingFlashcards) {
      return Making(
        'Reading your notes and writing flashcards…',
        scanProgress: viewModel.scanProgress,
      );
    }
    final cards = viewModel.flashcards;
    if (cards.isEmpty) {
      return ListView(
        children: [
          if (!viewModel.canUseAi) const AiOffCard(),
          StartCard(
            icon: LucideIcons.layers,
            text:
                "The AI turns this notebook's notes into flashcards. Each "
                "card comes back just before you'd forget it.",
            action: 'Make flashcards',
            onPressed: viewModel.canMake ? make : null,
          ),
          PlanNote(viewModel: viewModel),
          Center(
            child: TextButton.icon(
              onPressed: () => _editCard(context, viewModel),
              icon: const Icon(LucideIcons.plus),
              label: const Text('Or write your own card'),
            ),
          ),
        ],
      );
    }
    final theme = Theme.of(context);
    final spaced = viewModel.spacedReview;
    final due = viewModel.dueCount;
    final nextDue = viewModel.nextDue;
    return ListView(
      padding: EdgeInsets.only(
        bottom: 32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (!viewModel.canUseAi) const AiOffCard(),
        Card(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  !spaced
                      ? (cards.length == 1 ? '1 card' : '${cards.length} cards')
                      : due == 0
                      ? 'All caught up'
                      : due == 1
                      ? '1 card to review'
                      : '$due cards to review',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  !spaced
                      ? 'Flip through them all, in order.'
                      : due == 0 && nextDue != null
                      ? 'The next ones are due in '
                            '${waitText(nextDue.difference(DateTime.now().toUtc()))}.'
                      : cards.length == 1
                      ? '1 card in this notebook.'
                      : '${cards.length} cards in this notebook.',
                ),
                const SizedBox(height: 12),
                EvenRow(
                  children: [
                    if (spaced)
                      FilledButton.icon(
                        onPressed: due == 0 ? null : () => _review(context),
                        icon: const Icon(LucideIcons.play),
                        label: const Text('Review'),
                      ),
                    (spaced ? OutlinedButton.icon : FilledButton.icon)(
                      onPressed: () => _review(context, practice: true),
                      icon: const Icon(LucideIcons.layers),
                      label: Text(spaced ? 'Practice all' : 'Practice'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Smart review'),
                  subtitle: Text(
                    spaced
                        ? 'After each answer, tap Forgot, Hard, Good or Easy. '
                              "Cards come back just before you'd forget "
                              'them.'
                        : 'Off: no rating, cards are just flipped through. '
                              'Turn on to have them come back on a schedule.',
                  ),
                  value: spaced,
                  onChanged: viewModel.setSpacedReview,
                ),
                if (spaced) const FlashcardReminderTile(),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: EvenRow(
            children: [
              OutlinedButton.icon(
                onPressed: viewModel.canMake ? make : null,
                icon: const Icon(LucideIcons.sparkles),
                label: const Text('Make with AI'),
              ),
              OutlinedButton.icon(
                onPressed: () => _editCard(context, viewModel),
                icon: const Icon(LucideIcons.plus),
                label: const Text('Add card'),
              ),
            ],
          ),
        ),
        PlanNote(viewModel: viewModel),
        const SizedBox(height: 8),
        for (final card in cards)
          ListTile(
            title: Text(card.front),
            subtitle: Text(card.back),
            trailing: card.isNew
                ? Text(
                    'New',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                : null,
            onTap: () => _editCard(context, viewModel, card),
          ),
      ],
    );
  }

  /// Reviews the due cards, or with [practice] flips through all of them.
  void _review(BuildContext context, {bool practice = false}) {
    // It would cover the buttons.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (practice) {
      viewModel.startPractice();
    } else {
      viewModel.startReview();
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider<CardReview>.value(
          value: viewModel,
          child: const ReviewScreen(),
        ),
      ),
    );
  }
}

/// Writes a new flashcard, or changes or deletes [card].
Future<void> _editCard(
  BuildContext context,
  StudyViewModel viewModel, [
  Flashcard? card,
]) async {
  final messenger = ScaffoldMessenger.of(context);
  final edit = await showDialog<_CardEdit>(
    context: context,
    builder: (context) => _CardDialog(card: card),
  );
  switch (edit) {
    case _CardEdit(delete: true):
      await viewModel.deleteFlashcard(card!);
      messenger
        // At once, so Undo is never for one deleted earlier.
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Deleted the flashcard.'),
            persist: false,
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => unawaited(viewModel.putBackFlashcard(card)),
            ),
          ),
        );
    case _CardEdit(:final front, :final back) when card == null:
      await viewModel.addFlashcard(front: front, back: back);
    case _CardEdit(:final front, :final back):
      await viewModel.editFlashcard(card!, front: front, back: back);
    case null:
      break;
  }
}

/// What the card dialog was closed with.
class _CardEdit {
  const _CardEdit({this.front = '', this.back = '', this.delete = false});

  final String front;
  final String back;
  final bool delete;
}

class _CardDialog extends StatefulWidget {
  const _CardDialog({this.card});

  final Flashcard? card;

  @override
  State<_CardDialog> createState() => _CardDialogState();
}

class _CardDialogState extends State<_CardDialog> {
  late final _front = TextEditingController(text: widget.card?.front);
  late final _back = TextEditingController(text: widget.card?.back);

  /// Whether to say which side is empty: not before the user is done.
  bool _tried = false;

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  void _save() {
    final front = _front.text.trim();
    final back = _back.text.trim();
    if (front.isEmpty || back.isEmpty) {
      setState(() => _tried = true);
    } else {
      Navigator.pop(context, _CardEdit(front: front, back: back));
    }
  }

  /// [words] when [side] is empty.
  Widget? _missing(TextEditingController side, String words) =>
      problemIn(_tried && side.text.trim().isEmpty ? words : null);

  @override
  Widget build(BuildContext context) => UnsavedForm<_CardEdit>(
    isChanged: () =>
        _front.text != (widget.card?.front ?? '') ||
        _back.text != (widget.card?.back ?? ''),
    child: _form(context),
  );

  Widget _form(BuildContext context) {
    return AlertDialog(
      title: Text(widget.card == null ? 'New flashcard' : 'Flashcard'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Room for the label, which a dialog cuts off otherwise.
            const SizedBox(height: 8),
            TextField(
              controller: _front,
              autofocus: widget.card == null,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Front: question or term',
                error: _missing(_front, 'Type a question or a term.'),
              ),
              onChanged: (_) => _tried ? setState(() {}) : null,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _back,
              minLines: 1,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Back: answer',
                error: _missing(_back, 'Type the answer.'),
              ),
              onChanged: (_) => _tried ? setState(() {}) : null,
            ),
          ],
        ),
      ),
      actions: [
        if (widget.card != null)
          TextButton(
            onPressed: () =>
                Navigator.pop(context, const _CardEdit(delete: true)),
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
