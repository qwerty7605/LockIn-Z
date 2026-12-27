import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../view_models/study_view_model.dart';
import 'plan_note.dart';
import 'study_messages.dart';
import 'focus_sheet.dart';

/// The AI's summary of the notebook's notes.
class SummaryTab extends StatelessWidget {
  const SummaryTab({super.key, required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final summary = viewModel.summary;
    void make() => askThenMake(context, viewModel, StudyMaking.summary);
    if (viewModel.isMakingSummary) {
      return Making(
        'Reading your notes and writing a summary…',
        scanProgress: viewModel.scanProgress,
      );
    }
    if (summary == null) {
      return ListView(
        children: [
          if (!viewModel.canUseAi) const AiOffCard(),
          StartCard(
            icon: LucideIcons.fileText,
            text:
                "The AI reads this notebook's notes and sums up the main "
                'ideas, to revise from.',
            action: 'Make summary',
            onPressed: viewModel.canMake ? make : null,
          ),
          PlanNote(viewModel: viewModel),
        ],
      );
    }
    final theme = Theme.of(context);
    return SelectionArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          for (final section in summary.sections) ...[
            if (section.heading.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Text(
                  section.heading,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            for (final point in section.points)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(point)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
          const Divider(height: 32),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Made '
                  '${MaterialLocalizations.of(context).formatMediumDate(summary.createdAt.toLocal())}'
                  ' from your notes.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              OutlinedButton.icon(
                onPressed: viewModel.canMake ? make : null,
                icon: const Icon(LucideIcons.refreshCw),
                label: const Text('Make again'),
              ),
            ],
          ),
          if (!viewModel.canUseAi) const AiOffCard(),
          PlanNote(viewModel: viewModel),
        ],
      ),
    );
  }
}
