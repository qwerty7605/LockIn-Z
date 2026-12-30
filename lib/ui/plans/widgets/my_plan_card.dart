import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/study_plan.dart';
import '../../core/plan_text.dart';
import '../../core/try_or_tell.dart';
import '../view_models/plans_view_model.dart';
import 'plan_offers.dart';

/// The plan the user has: how much of it is used, what comes next, and more
/// pages once it's used up.
class MyPlanCard extends StatelessWidget {
  const MyPlanCard({super.key, required this.viewModel, required this.plan});

  final PlansViewModel viewModel;
  final MyPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paid = plan.paid;
    final isGoing = paid != null && !plan.hasEnded;
    final refillUntil = plan.refillUntil;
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
                if (plan.hasEnded)
                  Text(planOverText(context, plan, now: viewModel.now))
                else ...[
                  if (plan.refillLeft > 0) ...[
                    _Meter(
                      label: 'Refill',
                      left: plan.refillLeft,
                      all: viewModel.plans.refillPdfs.toDouble(),
                      note: refillUntil == null
                          ? 'Used first.'
                          : 'Used first. It ends on ${_day(context, refillUntil)}.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  _Meter(
                    label: plan.isTrial ? 'So far' : 'This month',
                    left: plan.isUsedUp ? 0 : plan.left,
                    all: plan.pdfs,
                    note: _resets(context),
                  ),
                ],
                for (final line in _whatComes(context)) ...[
                  const SizedBox(height: 4),
                  _Quiet(line),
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

  String _day(BuildContext context, DateTime time) =>
      planDay(context, time, now: viewModel.now);

  /// Whether the user pays again on the day it resets.
  bool get _paysWhenItResets =>
      plan.renews && plan.next == null && plan.newOnesAt == plan.until;

  /// When none of it is used again; null if that isn't known to come.
  String? _resets(BuildContext context) {
    if (plan.isTrial) return plan.isUsedUp ? null : 'It never expires.';
    final again = plan.newOnesAt;
    if (again == null || plan.isUnpaid) return null;
    final when = 'Resets on ${_day(context, again)}';
    return _paysWhenItResets ? '$when, when you pay again.' : '$when.';
  }

  /// What becomes of the plan, line by line.
  List<String> _whatComes(BuildContext context) {
    const stays = 'Everything you made with it stays.';
    if (plan.hasEnded) return const [stays];
    final until = plan.until;
    if (plan.isTrial || until == null) return [if (plan.isUsedUp) stays];
    final day = _day(context, until);
    final next = plan.next;
    return [
      if (plan.isUnpaid)
        "Your last payment didn't go through. Fix that by $day, or the plan "
            'ends.'
      else if (next != null)
        'On $day it changes to ${paidPlanText(next)}.'
      else if (!plan.renews)
        "It ends on $day. You don't pay again."
      else if (!_paysWhenItResets)
        'You pay again on $day.',
      if (plan.isUsedUp) stays,
    ];
  }
}

/// How much of something is used: what it is, how many percent of it, a bar
/// that fills up, and a note.
class _Meter extends StatelessWidget {
  const _Meter({
    required this.label,
    required this.left,
    required this.all,
    required this.note,
  });

  final String label;
  final double left;
  final double all;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              const SizedBox(width: 12),
              Text('${capital(usedPercentText(left: left, all: all))} used'),
            ],
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: all <= 0 ? 1 : (1 - left / all).clamp(0, 1),
              minHeight: 8,
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
          ),
          if (note != null) ...[const SizedBox(height: 8), _Quiet(note)],
        ],
      ),
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// More pages, for a plan that's used up.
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
            label: Text('Get more for ${refill.price}'),
          ),
          const SizedBox(height: 4),
          Text(
            'Up to ${pagesText(context, viewModel.plans.refillPdfs, more: true)}'
            ', to use by ${planDay(context, until, now: viewModel.now)}. You '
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
