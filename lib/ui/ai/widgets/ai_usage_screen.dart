import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/ai_text.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../view_models/ai_usage_view_model.dart';

/// How much the study tools have used the AI on this phone, and about
/// what it cost.
class AiUsageScreen extends StatelessWidget {
  const AiUsageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AiUsageViewModel>();
    return Scaffold(
      appBar: AppBar(title: const ScreenTitle('AI usage')),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(
                    padding: EdgeInsets.only(
                      top: 8,
                      bottom: 24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Text(
                          viewModel.isAvailable
                              ? 'Summaries, quizzes and flashcards are made by '
                                    "ChatGPT (${viewModel.model}). To make them, "
                                    "your notes' words are sent to OpenAI, also "
                                    'those in PDFs and photos. The photos '
                                    'themselves are never sent.'
                              : "Study tools aren't switched on in this copy "
                                    'of the app.',
                        ),
                      ),
                      _Heading('Used on this ${deviceName(context)}'),
                      _Usage(viewModel: viewModel),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _Usage extends StatelessWidget {
  const _Usage({required this.viewModel});

  final AiUsageViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final usage = viewModel.usage;
    final cost = viewModel.cost;
    final since = usage.since;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (since == null)
            const Text('Nothing yet.')
          else ...[
            Text(
              usage.requests == 1
                  ? 'Asked the AI once since '
                        '${MaterialLocalizations.of(context).formatMediumDate(since.toLocal())}.'
                  : 'Asked the AI ${countText(usage.requests)} times since '
                        '${MaterialLocalizations.of(context).formatMediumDate(since.toLocal())}.',
            ),
            const SizedBox(height: 8),
            Text(
              'It read ${countText(usage.tokens.input)} tokens and wrote '
              '${countText(usage.tokens.output)}, counting its thinking.'
              '${usage.tokens.reused > 0 ? ' ${countText(usage.tokens.reused)} '
                        'of what it read was kept from a request just '
                        'before, which costs a tenth as much.' : ''}',
            ),
            const SizedBox(height: 8),
            Text(
              cost == null
                  ? "The app doesn't know what ${viewModel.model} costs."
                  : 'About ${dollarText(cost)} at ${viewModel.model} '
                        'prices.',
              style: theme.textTheme.titleMedium,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'A token is about four letters. OpenAI\'s usage page, '
            'platform.openai.com/usage, has the exact amount.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (since != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _reset(context),
              icon: const Icon(LucideIcons.rotateCcw),
              label: const Text('Count from zero'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _reset(BuildContext context) async {
    final reset = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Count from zero?'),
        content: Text(
          'This only resets the count on this ${deviceName(context)}. It '
          'changes nothing on the OpenAI account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Count from zero'),
          ),
        ],
      ),
    );
    if (reset ?? false) await viewModel.resetUsage();
  }
}
