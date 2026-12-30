import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../data/repositories/study_repository.dart';
import '../../../data/services/screen_awake.dart';
import '../../../domain/models/notebook_text.dart';
import '../../core/ai_text.dart';
import '../../core/layout/window_size.dart';
import '../../core/plan_text.dart';
import '../view_models/study_view_model.dart';

/// Runs [make], then tells how much of the plan it used and what was left out,
/// if there's anything to tell, or why it couldn't be made.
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
  final before = viewModel.plans.yours;
  try {
    final made = await make();
    if (!messenger.mounted) return;
    final cost = made.tokens.costWith(viewModel.model);
    final plans = viewModel.plans;
    final news = [
      if (made.source.cutShort)
        'That was more than the AI reads at once, so it stopped at page '
            '${made.source.pages.last.number}. What comes after that was '
            'left out.',
      if (made.source.handwritingUnread && !viewModel.leavesHandwritingOut)
        "Handwriting was left out, as it couldn't be read.",
      if (plans.yours case final yours? when plans.isOn)
        yours.isUsedUp
            // The user may have left the screen by now.
            ? planOverText(messenger.context, yours, now: viewModel.planNow)
            : [
                ?justUsedText(before, plans),
                '${planUsedText(plans)}.',
              ].join(' '),
      if (viewModel.showsCosts)
        onlyYouText(
          'used ${countText(made.tokens.total)} tokens'
          '${cost == null ? '' : ', about ${dollarText(cost)}'}.',
        ),
    ];
    if (news.isNotEmpty) tell(news.join('\n'));
  } on NothingToStudyException catch (error) {
    // Asks about the handwriting again next time.
    viewModel.leavesHandwritingOut = false;
    final read = error.notebookText;
    final all = error.pages == null;
    tell(
      read.handwritingUnread
          ? 'Without the handwriting, '
                '${all ? 'this notebook has' : 'these pages have'} no words '
                'to study.'
          : read.hasPictures
          ? "No words could be read in ${all ? "this notebook's" : 'the'} "
                'pictures or scanned pages. Sharp photos and scans of printed '
                'pages work best. Neat handwriting can work too, but '
                "joined-up letters mostly don't."
          : all
          ? 'This notebook has no words to study yet. Type or write some '
                'notes first, or add photos of printed pages.'
          : 'These pages have no words to study. Choose other pages.',
    );
  } on ReadingStoppedException {
    // They left the screen, which is how to stop it.
  } on AiException catch (error) {
    tell(aiProblemText(error, withCause: viewModel.showsCosts));
  }
}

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
          "Study guides aren't switched on in this copy of the app. "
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

/// Shows that the AI is at work, or that the device reads the notes' scanned
/// pages first.
class Making extends StatelessWidget {
  const Making(
    this.text, {
    super.key,
    required this.scanProgress,
    this.screenAwake = const ScreenAwake(),
  });

  final String text;

  /// The scanned page being read; null if none is.
  final ScanProgress? scanProgress;

  final ScreenAwake screenAwake;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: switch (scanProgress) {
            null => [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(text, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text('This can take a minute.', style: small),
            ],
            (:final page, :final pages) => [
              _KeepsScreenOn(screenAwake),
              Text(
                'Reading scanned pages: page $page of $pages',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: LinearProgressIndicator(value: (page - 1) / pages),
              ),
              const SizedBox(height: 16),
              Text(
                "Stay on this screen until it's done. Your "
                '${deviceName(context)} reads each page only once, so next '
                'time is quicker.',
                textAlign: TextAlign.center,
                style: small,
              ),
            ],
          },
        ),
      ),
    );
  }
}

/// Keeps the screen from turning off while it's there: the device would
/// fall asleep and stop reading.
class _KeepsScreenOn extends StatefulWidget {
  const _KeepsScreenOn(this.screenAwake);

  final ScreenAwake screenAwake;

  @override
  State<_KeepsScreenOn> createState() => _KeepsScreenOnState();
}

class _KeepsScreenOnState extends State<_KeepsScreenOn> {
  @override
  void initState() {
    super.initState();
    unawaited(_keepOn(true));
  }

  @override
  void dispose() {
    unawaited(_keepOn(false));
    super.dispose();
  }

  Future<void> _keepOn(bool on) async {
    try {
      await widget.screenAwake.keepOn(on);
    } on Exception {
      // It turns off as usual, then.
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
