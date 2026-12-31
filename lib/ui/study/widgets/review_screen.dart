import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/ai_report.dart';
import '../../../domain/models/flashcard.dart';
import '../../flashcards/widgets/flashcard_reminder.dart';
import '../../reading/widgets/read_cards_button.dart';
import '../view_models/card_review.dart';
import 'ai_report_sheet.dart';
import 'wait_text.dart';

/// Shows the flashcards one at a time: the front, then, with a tap anywhere
/// on the card, the answer. In a review, how well it was remembered comes
/// next; in practice, the next card.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<CardReview>();
    final card = viewModel.reviewCard;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          card == null
              ? (viewModel.isPracticing ? 'Practice' : 'Review')
              : viewModel.isPracticing
              ? 'Card ${viewModel.practicePlace.at} of '
                    '${viewModel.practicePlace.of}'
              : viewModel.reviewLeft == 1
              ? '1 card left'
              : '${viewModel.reviewLeft} cards left',
        ),
        actions: [
          ReadCardsButton(
            text: card == null
                ? null
                : viewModel.answerShown
                ? card.back
                : card.front,
          ),
          if (card != null)
            IconButton(
              tooltip: AiWork.flashcard.report,
              icon: const Icon(LucideIcons.flag),
              onPressed: () => showAiReportSheet(
                context,
                work: AiWork.flashcard,
                // The answer isn't given away before it's asked for.
                text: [
                  card.front,
                  if (viewModel.answerShown) card.back,
                ].join('\n\n'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: card == null
                ? _Done(viewModel: viewModel)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Card(
                          margin: const EdgeInsets.all(16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: viewModel.flipCard,
                            child: SizedBox.expand(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  children: [
                                    if (viewModel.notebookOf(card)
                                        case final notebook?) ...[
                                      Text(
                                        notebook,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                    Text(
                                      card.front,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.headlineSmall,
                                    ),
                                    if (viewModel.answerShown) ...[
                                      const Divider(height: 48),
                                      Text(
                                        card.back,
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.titleLarge,
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 32),
                                      Text(
                                        'Tap the card to see the answer',
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: viewModel.isPracticing
                            ? _PracticeButtons(viewModel: viewModel)
                            : viewModel.answerShown
                            ? _Ratings(viewModel: viewModel)
                            : FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(56),
                                ),
                                onPressed: viewModel.showAnswer,
                                child: const Text('Show answer'),
                              ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Back and forward through the cards in practice.
class _PracticeButtons extends StatelessWidget {
  const _PracticeButtons({required this.viewModel});

  final CardReview viewModel;

  @override
  Widget build(BuildContext context) {
    final last = viewModel.reviewLeft == 1;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: viewModel.practicePlace.at == 1
                ? null
                : viewModel.previousCard,
            icon: const Icon(LucideIcons.chevronLeft),
            label: const Text('Previous'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: viewModel.nextCard,
            icon: Icon(last ? LucideIcons.check : LucideIcons.chevronRight),
            label: Text(last ? 'Finish' : 'Next'),
          ),
        ),
      ],
    );
  }
}

/// How well the answer was remembered, each with when the card comes back.
class _Ratings extends StatelessWidget {
  const _Ratings({required this.viewModel});

  final CardReview viewModel;

  static const _labels = {
    ReviewRating.again: 'Forgot',
    ReviewRating.hard: 'Hard',
    ReviewRating.good: 'Good',
    ReviewRating.easy: 'Easy',
  };

  @override
  Widget build(BuildContext context) {
    final next = viewModel.nextReviews;
    return Row(
      children: [
        for (final rating in ReviewRating.values) ...[
          if (rating != ReviewRating.again) const SizedBox(width: 8),
          Expanded(
            child:
                (rating == ReviewRating.good
                ? FilledButton.new
                : FilledButton.tonal)(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  onPressed: () => viewModel.rate(rating),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_labels[rating]!),
                      if (next[rating] case final wait?)
                        Text(
                          waitText(wait) == 'now' ? '<1 min' : waitText(wait),
                          // In the button's own color.
                          style: TextStyle(
                            fontSize: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.fontSize,
                          ),
                        ),
                    ],
                  ),
                ),
          ),
        ],
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.viewModel});

  final CardReview viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = viewModel.nextDue;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.partyPopper,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text('Done for now', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              [
                if (viewModel.isPracticing)
                  viewModel.reviewed == 1
                      ? 'You went through 1 card.'
                      : 'You went through ${viewModel.reviewed} cards.'
                else if (viewModel.reviewed == 1)
                  'You reviewed 1 card.'
                else
                  'You reviewed ${viewModel.reviewed} cards.',
                if (next != null && !viewModel.isPracticing)
                  'The next ones are due in '
                      '${waitText(next.difference(DateTime.now().toUtc()))}.',
              ].join(' '),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (viewModel.isPracticing)
                  OutlinedButton.icon(
                    onPressed: viewModel.practiceAgain,
                    icon: const Icon(LucideIcons.rotateCcw),
                    label: const Text('Go again'),
                  ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Back to cards'),
                ),
              ],
            ),
            if (!viewModel.isPracticing) ...[
              const SizedBox(height: 24),
              const FlashcardReminderTile(),
            ],
          ],
        ),
      ),
    );
  }
}
