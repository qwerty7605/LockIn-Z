import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/plan_repository.dart';
import '../../../data/repositories/plans_preview.dart';
import '../../../data/services/pretend_plans.dart';
import '../../../data/services/shop.dart';
import '../../core/layout/window_size.dart';
import '../../core/plan_text.dart';
import '../../core/sheet.dart';

/// Opens the pages of a preview's pretend shop over [child], as a real shop
/// opens its own.
class PretendShopPages extends StatefulWidget {
  const PretendShopPages({super.key, required this.child});

  final Widget child;

  @override
  State<PretendShopPages> createState() => _PretendShopPagesState();
}

class _PretendShopPagesState extends State<PretendShopPages> {
  late final PretendShop _shop = context.read<PlansPreview>().shop;
  bool _isShowing = false;

  @override
  void initState() {
    super.initState();
    _shop.addListener(_showPage);
  }

  @override
  void dispose() {
    _shop.removeListener(_showPage);
    super.dispose();
  }

  Future<void> _showPage() async {
    final shop = _shop;
    final page = shop.asks;
    if (page == null || _isShowing) return;
    _isShowing = true;
    final answer = await showSheet<Object>(
      context,
      builder: (context) => _ShopPage(shop: shop, page: page),
    );
    _isShowing = false;
    switch (answer) {
      case final bool goesOn:
        shop.setGoesOn(goesOn);
      case final PurchaseState state:
        shop.answer(state);
      default:
        shop.answer(PurchaseState.cancelled);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// At the top of the Plans screen in a preview: says that nothing is paid, and
/// has buttons to see what comes later.
class PlansPreviewCard extends StatelessWidget {
  const PlansPreviewCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = context.watch<PlansPreview>();
    final today = preview.now();
    final yours = context.watch<PlanRepository>().plans.yours;
    Future<void> then(VoidCallback change) {
      change();
      return context.read<PlanRepository>().refresh();
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Only a preview: nothing is paid, and no plan is real. In '
                'here it is '
                '${MaterialLocalizations.of(context).formatShortDate(today)}.',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (label, change) in [
                    (
                      'Use 10%',
                      yours == null ? null : () => preview.use(yours.pdfs / 10),
                    ),
                    ('Skip a month', preview.skipMonth),
                    ('Start over', preview.startOver),
                  ])
                    OutlinedButton(
                      onPressed: change == null ? null : () => then(change),
                      child: Text(label),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the shop would show now, in the app's own look so nobody takes it for
/// the real one.
class _ShopPage extends StatelessWidget {
  const _ShopPage({required this.shop, required this.page});

  final PretendShop shop;
  final PretendPage page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final offer = page.offer;
    final plan = offer?.plan;
    final (title, choices) = offer == null
        ? (
            shop.goesOn ?? false
                ? 'Your plan goes on until you end it.'
                : "Your plan ends when what you paid for is over.",
            <(String, Object)>[
              if (shop.goesOn ?? false)
                ('End my plan', false)
              else if (shop.goesOn != null)
                ('Keep my plan', true),
            ],
          )
        : (
            plan == null
                ? 'More pages, for ${offer.price} once'
                : '${paidPlanText(plan)}, for ${offer.price} '
                      '${plan.period.label}',
            const <(String, Object)>[
              ('Pay', PurchaseState.paid),
              ('Pay later, in a store', PurchaseState.waiting),
              ("The payment doesn't go through", PurchaseState.failed),
            ],
          );
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + coveredBottom(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Here is ${shop.name}'s own page later",
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(title),
            const SizedBox(height: 16),
            for (final (index, (label, answer)) in choices.indexed) ...[
              (index == 0 ? FilledButton.new : OutlinedButton.new)(
                onPressed: () => Navigator.of(context).pop(answer),
                child: Text(label),
              ),
              const SizedBox(height: 8),
            ],
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}
