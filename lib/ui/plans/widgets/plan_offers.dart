import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/plan_repository.dart';
import '../../../domain/models/study_plan.dart';
import '../../core/choice_bar.dart';
import '../../core/plan_text.dart';
import '../../core/try_or_tell.dart';
import '../view_models/plans_view_model.dart';

/// Opens the shop's page to pay for [offer].
Future<void> buyFrom(
  BuildContext context,
  PlansViewModel viewModel,
  ShopOffer offer,
) => tryOrTell(
  context,
  () => viewModel.buy(offer),
  "${viewModel.shopName} couldn't be opened. Try again later.",
);

/// The plans there are, by the month or the year. Who used up their plan sees
/// only the refill until they ask for these: one thing to choose is enough.
class PlanOffers extends StatefulWidget {
  const PlanOffers({super.key, required this.viewModel});

  final PlansViewModel viewModel;

  @override
  State<PlanOffers> createState() => _PlanOffersState();
}

class _PlanOffersState extends State<PlanOffers> {
  bool _isAsked = false;

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final yours = viewModel.yours;
    final isPaid = yours?.paid != null && !yours!.hasEnded;
    if (viewModel.isShopSilent || !viewModel.canBuy) {
      return _NoOffers(viewModel: viewModel);
    }
    // A plan whose payment is late can't change before that's settled.
    if (isPaid && yours.isUnpaid) return const SizedBox.shrink();
    if (isPaid && yours.isUsedUp && viewModel.refill != null && !_isAsked) {
      return Center(
        child: TextButton(
          onPressed: () => setState(() => _isAsked = true),
          child: const Text('See the plans'),
        ),
      );
    }
    final free = viewModel.monthsFree;
    final cards = [
      for (final plan in viewModel.plans.pdfs.keys)
        _Offer(
          viewModel: viewModel,
          plan: (plan: plan, period: viewModel.period),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceBar(
          choices: const {
            PlanPeriod.month: 'Monthly',
            PlanPeriod.year: 'Yearly',
          },
          picked: viewModel.period,
          onPicked: (period) => viewModel.period = period,
        ),
        if (free > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'By the year, $free ${free == 1 ? 'month is' : 'months are'} '
              'free.',
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 480
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: cards,
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [for (final card in cards) Expanded(child: card)],
                  ),
                ),
        ),
      ],
    );
  }
}

/// One plan: what it costs, how much there is in it, and a button to get it.
class _Offer extends StatelessWidget {
  const _Offer({required this.viewModel, required this.plan});

  final PlansViewModel viewModel;
  final PaidPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final pdfs = viewModel.plans.pdfs[plan.plan]!;
    final offer = viewModel.offerOf(plan);
    final yours = viewModel.yours;
    final hasPlan = yours?.paid != null && !yours!.hasEnded;
    final isYours = hasPlan && yours.paid == plan;
    final start = viewModel.startOf(plan);
    final isComing = hasPlan && yours.next == plan && start != null;
    final name = plan.plan.label;
    String day(DateTime time) => planDay(context, time, now: viewModel.now);
    final settled = isYours
        ? 'Your plan'
        : isComing
        ? 'Starts on ${day(start)}'
        : null;
    final (action, note) = !hasPlan
        ? ('Get $name', null)
        : (
            yours.paid?.plan == plan.plan
                ? 'Change to ${periodText(plan.period)}'
                : 'Change to $name',
            start == null
                ? 'Starts right away. ${viewModel.shopName} shows what you '
                      'pay now.'
                : 'Starts on ${day(start)}, when what you paid for is over.',
          );
    return Card(
      margin: EdgeInsets.zero,
      shape: isYours
          ? RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(Radius.circular(20)),
              side: BorderSide(color: theme.colorScheme.primary, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        // What there's to tap is at the end of the card, so it's in one line
        // with the other plan's beside it, whatever is above.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Some countries' prices are long, and go under the name.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(name, style: theme.textTheme.titleLarge),
                    ),
                    if (offer != null)
                      Text(
                        '${offer.price} ${plan.period.label}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Up to ${pagesText(context, pdfs)} a month'),
                const SizedBox(height: 4),
                Text(handoutsText(pdfs), style: quiet),
                if (settled == null && note != null) ...[
                  const SizedBox(height: 8),
                  Text(note, style: quiet),
                ],
                const SizedBox(height: 12),
              ],
            ),
            if (settled != null)
              _Settled(settled)
            else
              FilledButton(
                onPressed: offer == null || viewModel.isBusy
                    ? null
                    : () => buyFrom(context, viewModel, offer),
                child: Text(action),
              ),
          ],
        ),
      ),
    );
  }
}

/// In the place of a button, for a plan that needs none: the user has it, or
/// it's on its way.
class _Settled extends StatelessWidget {
  const _Settled(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(LucideIcons.check, size: 20),
        const SizedBox(width: 8),
        Flexible(
          child: Text(text, style: Theme.of(context).textTheme.labelLarge),
        ),
      ],
    ),
  );
}

/// Says that nothing can be bought now.
class _NoOffers extends StatelessWidget {
  const _NoOffers({required this.viewModel});

  final PlansViewModel viewModel;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      // The button has 12 of its own beside its words.
      padding: EdgeInsets.fromLTRB(16, 16, viewModel.isShopSilent ? 4 : 16, 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              viewModel.isShopSilent
                  ? "${viewModel.shopName} can't be reached, so nothing can "
                        'be bought right now.'
                  : "Plans can't be bought in this copy of the app yet.",
            ),
          ),
          if (viewModel.isShopSilent)
            TextButton(
              onPressed: viewModel.load,
              child: const Text('Try again'),
            ),
        ],
      ),
    ),
  );
}
