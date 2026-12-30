import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../routing/routes.dart';
import '../../core/screen_title.dart';
import '../../study/view_models/card_review.dart';
import '../../study/widgets/review_screen.dart';
import '../../study/widgets/wait_text.dart';
import '../view_models/flashcards_view_model.dart';
import 'flashcard_reminder.dart';

/// The flashcards of all notebooks: how many are due, a review of those, and
/// the reminder when there are any.
class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key});

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  /// Cards may have come due while the app was away.
  late final _lifecycle = AppLifecycleListener(
    onResume: () => unawaited(context.read<FlashcardsViewModel>().refresh()),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FlashcardsViewModel>();
    return Scaffold(
      appBar: AppBar(title: const ScreenTitle('Flashcards')),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: ListView(
                    padding: EdgeInsets.only(
                      bottom: 32 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: viewModel.notebooks.isEmpty
                        ? const [_NoCards()]
                        : [
                            _Due(viewModel: viewModel),
                            const Card(
                              margin: EdgeInsets.fromLTRB(16, 8, 16, 8),
                              clipBehavior: Clip.antiAlias,
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: FlashcardReminderProvider(
                                  child: FlashcardReminderFields(),
                                ),
                              ),
                            ),
                            for (final notebook in viewModel.notebooks)
                              _Notebook(
                                notebook,
                                spaced: viewModel.spacedReview,
                              ),
                          ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// How many cards are due in all notebooks, and the button to review them.
class _Due extends StatelessWidget {
  const _Due({required this.viewModel});

  final FlashcardsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spaced = viewModel.spacedReview;
    final due = viewModel.dueCount;
    final nextDue = viewModel.nextDue;
    final withDue = viewModel.notebooks.where((each) => each.due > 0).length;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              !spaced
                  ? _cards(viewModel.count)
                  : due == 0
                  ? 'All caught up'
                  : '${_cards(due)} to review',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              !spaced
                  ? "Smart review is off, so they don't come back by "
                        'themselves. Open a notebook to flip through its '
                        'cards.'
                  : due > 0
                  ? (withDue == 1
                        ? 'In 1 notebook.'
                        : 'In $withDue notebooks, reviewed in one go.')
                  : nextDue == null
                  ? 'No card is waiting.'
                  : 'The next ones are due in '
                        '${waitText(nextDue.difference(DateTime.now()))}.',
            ),
            const SizedBox(height: 12),
            if (!spaced)
              FilledButton.tonal(
                onPressed: viewModel.turnOnSpacedReview,
                child: const Text('Turn on Smart review'),
              )
            else
              FilledButton.icon(
                onPressed: due == 0 ? null : () => _review(context),
                icon: const Icon(LucideIcons.play),
                label: const Text('Review'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _review(BuildContext context) async {
    await viewModel.startReview();
    if (!context.mounted || viewModel.reviewCard == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider<CardReview>.value(
          value: viewModel,
          child: const ReviewScreen(),
        ),
      ),
    );
  }
}

/// A notebook with flashcards, which leads to them.
class _Notebook extends StatelessWidget {
  const _Notebook(this.notebook, {required this.spaced});

  final NotebookCards notebook;
  final bool spaced;

  @override
  Widget build(BuildContext context) {
    final nextDue = notebook.nextDue;
    return ListTile(
      leading: const Icon(LucideIcons.layers),
      title: Text(notebook.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        !spaced
            ? _cards(notebook.count)
            : notebook.due > 0
            ? '${notebook.due} to review · ${_cards(notebook.count)}'
            : nextDue == null
            ? _cards(notebook.count)
            : '${_cards(notebook.count)}, the next in '
                  '${waitText(nextDue.difference(DateTime.now()))}',
      ),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: () => context.push(Routes.flashcardsOf(notebook.id)),
    );
  }
}

/// Says how to get flashcards, as there are none.
class _NoCards extends StatelessWidget {
  const _NoCards();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      children: [
        Icon(
          LucideIcons.layers,
          size: 48,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          'No flashcards yet',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text(
          'Open a notebook, tap ⋮, then Study tools and Study guide. The AI '
          'can make cards from your notes, or you can write your own. The '
          'ones to review show here.',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

String _cards(int count) => count == 1 ? '1 card' : '$count cards';
