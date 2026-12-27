import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../routing/routes.dart';
import '../../core/plan_text.dart';
import '../view_models/study_view_model.dart';

/// What's left of the user's plan, under the buttons that use it, with the
/// way to more once that's nothing. Shows nothing while the study tools are
/// free for everyone.
class PlanNote extends StatelessWidget {
  const PlanNote({super.key, required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final plans = viewModel.plans;
    if (!viewModel.canUseAi || !plans.isOn) return const SizedBox.shrink();
    final yours = plans.yours;
    void open() => context.push(Routes.plansPath);
    if (viewModel.canMake) {
      return Center(
        child: TextButton.icon(
          onPressed: open,
          icon: const Icon(LucideIcons.chevronRight),
          iconAlignment: IconAlignment.end,
          label: Text(
            yours == null
                ? 'Free to try: ${pdfsText(plans.trialPdfs)}'
                : pdfsLeftText(yours),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final canRefill =
        yours?.paid != null && !yours!.hasEnded && plans.refillPdfs > 0;
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              yours == null
                  ? 'These are made by AI, which needs a plan.'
                  : planOverText(context, yours, now: viewModel.planNow),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: open,
              child: Text(
                canRefill ? 'Get ${plans.refillPdfs} more' : 'See the plans',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
