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
          : 'This notebook has no words to study yet. Type or write some '
                'notes first.',
    );
  } on AiException catch (error) {
    tell(aiProblemText(error));
  }
}

const _handwritingLeftOut =
    "Handwriting was left out, as its language isn't downloaded yet. Turn on "
    'Writing to text in the notebook to download it.';

/// Says why the AI can't be used here: the study tools are closed until a
/// code is entered, or this build has no AI server.
class AiOffCard extends StatelessWidget {
  const AiOffCard({super.key, required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    if (!viewModel.isLocked) {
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
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Summaries, quizzes and flashcards made by AI are closed for '
              'now: the AI costs money each time. People with a code can '
              'use them. Flashcards you write yourself still work.',
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => enterStudyCode(context, viewModel),
                child: const Text('Enter code'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for the code that opens the study tools, and opens them with it.
Future<void> enterStudyCode(
  BuildContext context,
  StudyViewModel viewModel,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final opened = await showDialog<bool>(
    context: context,
    builder: (context) => _StudyCodeDialog(viewModel: viewModel),
  );
  if (opened ?? false) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('The study tools are open on this phone.')),
      );
  }
}

class _StudyCodeDialog extends StatefulWidget {
  const _StudyCodeDialog({required this.viewModel});

  final StudyViewModel viewModel;

  @override
  State<_StudyCodeDialog> createState() => _StudyCodeDialogState();
}

class _StudyCodeDialogState extends State<_StudyCodeDialog> {
  final _code = TextEditingController();
  bool _isChecking = false;
  String? _problem;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_code.text.trim().isEmpty || _isChecking) return;
    setState(() {
      _isChecking = true;
      _problem = null;
    });
    try {
      await widget.viewModel.unlock(_code.text);
      if (mounted) Navigator.pop(context, true);
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _problem = error.problem == AiProblem.locked
            ? "That code doesn't work. Check it and try again."
            : aiProblemText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enter code'),
      content: TextField(
        controller: _code,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: 'Code',
          hintText: 'Like ABCD-EFGH-JKLM',
          errorText: _problem,
          errorMaxLines: 3,
        ),
        onSubmitted: (_) => _open(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _isChecking ? null : _open,
          child: Text(_isChecking ? 'Checking…' : 'Open'),
        ),
      ],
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
