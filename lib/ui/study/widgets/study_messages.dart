import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../data/repositories/study_repository.dart';
import '../../core/ai_text.dart';
import '../view_models/study_view_model.dart';

/// Runs [make], then tells what it used and what was left out, or why it
/// couldn't be made.
Future<void> makeWithAi<T>(
  BuildContext context,
  StudyViewModel viewModel,
  Future<Made<T>> Function() make,
) async {
  final messenger = ScaffoldMessenger.of(context);
  void tell(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        persist: false,
        duration: const Duration(seconds: 8),
      ),
    );
  try {
    final made = await make();
    final cost = made.tokens.costWith(viewModel.model);
    tell(
      [
        if (made.source.cutShort)
          'The notebook is longer than the AI reads at once, so its last '
              'pages were left out.',
        if (made.source.handwritingUnread) _handwritingLeftOut,
        'Used ${countText(made.tokens.total)} tokens'
            '${cost == null ? '' : ', about ${dollarText(cost)}'}.',
      ].join('\n'),
    );
  } on NothingToStudyException catch (error) {
    tell(
      error.notebookText.handwritingUnread
          ? "This notebook's handwriting can't be read yet. $_handwritingLeftOut"
          : error.notebookText.hasPictures
          ? "No words could be read in this notebook's pictures. Sharp photos "
                'of printed pages work best. Neat handwriting can work too, but '
                "joined-up letters mostly don't."
          : 'This notebook has no words to study yet. Type or write some '
                'notes first, or add photos of printed pages.',
    );
  } on AiException catch (error) {
    tell(aiProblemText(error));
  }
}

const _handwritingLeftOut =
    "Handwriting was left out, as its language isn't downloaded yet. Turn on "
    'Writing to text in the notebook to download it.';

/// Says the AI can't be used in this build, which has no AI server.
class AiOffCard extends StatelessWidget {
  const AiOffCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      margin: EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          "Study tools aren't switched on in this copy of the app. "
          'Flashcards you write yourself still work.',
        ),
      ),
    );
  }
}

/// What a study tool is, before anything has been made with it.
class StartCard extends StatelessWidget {
  const StartCard({
    super.key,
    required this.icon,
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final IconData icon;
  final String text;
  final String action;

  /// Null while it can't be used.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onPressed, child: Text(action)),
        ],
      ),
    );
  }
}

/// Shows that the AI is at work.
class Making extends StatelessWidget {
  const Making(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              'This can take a minute.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
