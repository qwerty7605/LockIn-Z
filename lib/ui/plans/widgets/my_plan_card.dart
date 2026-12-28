import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/study_plan.dart';
import '../../core/plan_text.dart';
import '../../core/try_or_tell.dart';
import '../view_models/plans_view_model.dart';
import 'plan_offers.dart';

/// The plan the user has: what's left of it, what comes next, and more PDFs
/// once it's used up.
class MyPlanCard extends StatelessWidget {
  const MyPlanCard({super.key, required this.viewModel, required this.plan});

  final PlansViewModel viewModel;
  final MyPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paid = plan.paid;
    final left = plan.left + plan.refillLeft;
    // A refill is only bought once the rest is used up.
    final all = plan.refillLeft == 0
        ? plan.pdfs
        : viewModel.plans.refillPdfs + (plan.left > 0 ? plan.pdfs : 0);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final isGoing = paid != null && !plan.hasEnded;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, isGoing ? 4 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    paid == null
                        ? 'Free try'
                        : '${plan.hasEnded ? 'Your last plan' : 'Your plan'}: '
                              '${paidPlanText(paid)}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 12),
                if (plan.hasEnded || plan.isUsedUp)
                  Text(planOverText(context, plan, now: viewModel.now))
                else ...[
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: all <= 0 ? 0 : (left / all).clamp(0, 1),
                      minHeight: 8,
                      borderRadius: const BorderRadius.all(Radius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(pdfsLeftText(plan)),
                ],
                for (final line in _whatComes(context)) ...[
                  const SizedBox(height: 4),
                  Text(line, style: quiet),
                ],
                if (isGoing && plan.isUsedUp) _Refill(viewModel: viewModel),
              ],
            ),
          ),
          if (isGoing)
            Padding(
              // The button has 12 of its own beside its words.
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => tryOrTell(
                    context,
                    viewModel.manage,
                    "${viewModel.shopName} couldn't be opened.",
                  ),
                  child: Text(
                    plan.isUnpaid
                        ? 'Fix it in ${viewModel.shopName}'
                        : 'Manage in ${viewModel.shopName}',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// When the plan has new PDFs, is paid again or ends, line by line.
  List<String> _whatComes(BuildContext context) {
    if (plan.isTrial) {
      return [if (!plan.isUsedUp) 'To try the Reviewer. They never expire.'];
    }
    if (plan.hasEnded) return const [];
    final again = plan.newOnesAt;
    final until = plan.until;
    final next = plan.next;
    final refillUntil = plan.refillUntil;
    final all = pdfsText(plan.pdfs.round());
    String day(DateTime time) => planDay(context, time, now: viewModel.now);
    return [
      if (plan.refillLeft > 0 && refillUntil != null)
        'Your refill is used first. Use it by ${day(refillUntil)}.',
      if (plan.isUnpaid && until != null)
        "Your last payment didn't go through. Fix that by ${day(until)}, or "
            'the plan ends.'
      else if (until != null) ...[
        if (again != null && again.isBefore(until) && !plan.isUsedUp)
          '$all again on ${day(again)}.',
        if (next != null)
          'On ${day(until)} it changes to ${paidPlanText(next)}.'
        else if (plan.renews)
          again == until && !plan.isUsedUp
              ? '$all again on ${day(until)}, when you pay again.'
              : 'You pay again on ${day(until)}.'
        else
          "It ends on ${day(until)}. You don't pay again.",
      ],
    ];
  }
}

/// More PDFs, for a plan that has none left.
class _Refill extends StatelessWidget {
  const _Refill({required this.viewModel});

  final PlansViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final refill = viewModel.refill;
    final until = viewModel.yours?.newRefillUntil;
    if (refill == null || until == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: viewModel.isBusy
                ? null
                : () => buyFrom(context, viewModel, refill),
            icon: const Icon(LucideIcons.plus),
            label: Text(
              'Get ${viewModel.plans.refillPdfs} more for ${refill.price}',
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'To use by ${planDay(context, until, now: viewModel.now)}. You '
            'pay for it once.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
