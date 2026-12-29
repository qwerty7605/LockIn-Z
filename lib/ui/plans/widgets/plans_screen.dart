import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/plan_repository.dart';
import '../../../data/services/pretend_plans.dart';
import '../../../domain/models/study_plan.dart';
import '../../core/plan_text.dart';
import '../../core/screen_title.dart';
import '../../core/try_or_tell.dart';
import '../view_models/plans_view_model.dart';
import 'my_plan_card.dart';
import 'plan_offers.dart';
import 'plans_preview.dart';

/// The user's plan for the study tools, and the plans there are.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, this.isPreview = isPlansPreview});

  final bool isPreview;

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  late final PlansViewModel _viewModel = context.read();
  final _scroll = ScrollController();
  Buying _told = Buying.nothing;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_showWhatBecomes);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_showWhatBecomes);
    _scroll.dispose();
    super.dispose();
  }

  /// What becomes of a payment stands at the top, and the button for it may be
  /// far below.
  void _showWhatBecomes() {
    final buying = _viewModel.buying;
    if (buying == _told) return;
    _told = buying;
    if (buying == Buying.nothing || !_scroll.hasClients) return;
    unawaited(
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PlansViewModel>();
    final screen = Scaffold(
      appBar: AppBar(title: const ScreenTitle('Plans')),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: ListView(
                    controller: _scroll,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      if (widget.isPreview) const PlansPreviewCard(),
                      if (viewModel.plans.isOn)
                        ..._plans(context, viewModel)
                      else
                        const Text(
                          'Summaries, flashcards and quizzes are free for '
                          'everyone now. You need no plan.',
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
    return widget.isPreview ? PretendShopPages(child: screen) : screen;
  }

  static List<Widget> _plans(BuildContext context, PlansViewModel viewModel) {
    final yours = viewModel.yours;
    final isPaid = yours?.paid != null && !yours!.hasEnded;
    // Who paid already isn't asked to choose again.
    final isLate = viewModel.buying == Buying.late;
    return [
      if (viewModel.buying != Buying.nothing) BuyingCard(viewModel: viewModel),
      if (!isPaid && !isLate) const _WhatPlansDo(),
      if (yours != null)
        MyPlanCard(viewModel: viewModel, plan: yours)
      else if (viewModel.plans.trialPdfs > 0 && !isLate)
        _FreeTry(pdfs: viewModel.plans.trialPdfs),
      if (!isLate) PlanOffers(viewModel: viewModel),
      _Explained(viewModel: viewModel),
    ];
  }
}

/// What there is in every plan. It stands above how much each one has: that
/// says nothing to who doesn't know of what.
class _WhatPlansDo extends StatelessWidget {
  const _WhatPlansDo();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Turn your notes into',
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),
          for (final what in const [
            'Summaries',
            'Flashcards, up to 50 at a time',
            'Quizzes, up to 50 questions at a time',
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(LucideIcons.check, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(what)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Both plans have all of this, for your PDFs, photos of handouts '
            'and notes. Everything else in LockIn Z is free.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// What the user can make before they pay for anything.
class _FreeTry extends StatelessWidget {
  const _FreeTry({required this.pdfs});

  final int pdfs;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: const Icon(LucideIcons.gift),
      title: Text('Try it for free: up to ${pagesText(context, pdfs)}'),
      subtitle: Text(
        '${handoutsText(pdfs)} It starts with the first thing you make in a '
        'notebook, under Study guide.',
      ),
    ),
  );
}

/// How much things use, how paying works, and where the notes go.
class _Explained extends StatelessWidget {
  const _Explained({required this.viewModel});

  final PlansViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shop = viewModel.shopName;
    Widget part(String title, String text) => Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HowMuchThingsUse(plans: viewModel.plans.pdfs),
        part(
          'Paying',
          'You pay in $shop, and again every month or year until you end '
              'the plan there. It stays yours until what you paid for is '
              "over. What you don't use in a month isn't added to the next.",
        ),
        part(
          'Your notes',
          "To make these, your notes' words are sent to OpenAI, also those "
              'in PDFs and photos. The photos themselves are never sent.',
        ),
        const SizedBox(height: 12),
        _BringBack(viewModel: viewModel),
      ],
    );
  }
}

/// Some examples of what uses how much of each plan, in columns.
class _HowMuchThingsUse extends StatelessWidget {
  const _HowMuchThingsUse({required this.plans});

  final Map<StudyPlan, int> plans;

  /// What each counts as, in the server's PDFs, worked out from the 50-page one
  /// measured on 2026-12-21: more pages are more to read, and as much to write.
  static const _examples = [
    (what: '20-page handout', pdfs: pdfsOfHandout),
    (what: '50-page PDF', pdfs: 0.97),
    (what: '100-page PDF', pdfs: 1.57),
  ];

  /// How much of each plan [pdfs] is, to read out.
  String _ofEach(double pdfs) => [
    for (final MapEntry(key: plan, value: all) in plans.entries)
      '${aboutPercentText(pdfs, all)} of ${plan.label}',
  ].join(', ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget row(String what, List<String> each, {String? label}) => Semantics(
      // Else all rows are read out as one.
      container: true,
      label: label,
      excludeSemantics: label != null,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Expanded(flex: 2, child: Text(what, style: quiet)),
            for (final text in each)
              Expanded(
                child: Text(text, textAlign: TextAlign.end, style: quiet),
              ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'How much one file uses',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Of one month, for a summary, 50 flashcards and a quiz of 50 '
            'questions together. A summary alone uses about a third of that.',
            style: quiet,
          ),
          ExcludeSemantics(
            child: row('', [for (final plan in plans.keys) plan.label]),
          ),
          for (final (:what, :pdfs) in _examples)
            row(what, [
              for (final all in plans.values) aboutPercentText(pdfs, all),
            ], label: '$what: ${_ofEach(pdfs)}'),
        ],
      ),
    );
  }
}

/// Looks for a plan the user has already, for a new phone.
class _BringBack extends StatefulWidget {
  const _BringBack({required this.viewModel});

  final PlansViewModel viewModel;

  @override
  State<_BringBack> createState() => _BringBackState();
}

class _BringBackState extends State<_BringBack> {
  bool _isLooking = false;

  Future<void> _look() async {
    final messenger = ScaffoldMessenger.of(context);
    void tell(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    final shop = widget.viewModel.shopName;
    setState(() => _isLooking = true);
    try {
      tell(
        await widget.viewModel.bringBack()
            ? 'Your plan is back.'
            : 'No plan found. In $shop, use the account you paid with.',
      );
    } on PlanException {
      tell("The server can't be reached right now. Try again later.");
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      tell("$shop can't be reached right now. Try again later.");
    } finally {
      if (mounted) setState(() => _isLooking = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(LucideIcons.smartphone),
    title: const Text('Bring back my plan'),
    subtitle: const Text(
      'For a new phone or tablet, or after installing the app again.',
    ),
    trailing: _isLooking
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(LucideIcons.chevronRight),
    onTap: _isLooking ? null : _look,
  );
}

/// How buying something stands.
class BuyingCard extends StatelessWidget {
  const BuyingCard({super.key, required this.viewModel});

  final PlansViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final shop = viewModel.shopName;
    final (icon, text) = switch (viewModel.buying) {
      Buying.nothing => (null, ''),
      Buying.waiting => (
        LucideIcons.hourglass,
        '$shop waits for your payment. It counts as soon as that arrives.',
      ),
      Buying.settingUp => (null, 'Setting up what you paid for…'),
      Buying.late => (
        LucideIcons.cloudOff,
        "You've paid, but the server can't be reached to set it up. The app "
            "keeps trying by itself. You don't have to pay again.",
      ),
      Buying.done => (LucideIcons.circleCheck, "Thank you! It's all set up."),
      Buying.failed => (
        LucideIcons.triangleAlert,
        "$shop couldn't take the payment. Try again, or pay another way "
            'there.',
      ),
      Buying.refused => (
        LucideIcons.triangleAlert,
        "$shop says this wasn't paid for. If it was, your money comes back "
            'by itself in a few days.',
      ),
      Buying.refillLost => (
        LucideIcons.triangleAlert,
        'Your plan was over before this was paid for, so your money comes '
            'back by itself in a few days.',
      ),
    };
    final isLate = viewModel.buying == Buying.late;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        // The button at its end has room around its words already.
        padding: EdgeInsets.fromLTRB(16, 16, isLate ? 4 : 16, isLate ? 4 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                if (icon == null)
                  const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  )
                else
                  Icon(icon),
                const SizedBox(width: 16),
                Expanded(child: Semantics(liveRegion: true, child: Text(text))),
                if (isLate) const SizedBox(width: 12),
              ],
            ),
            if (isLate)
              TextButton(
                onPressed: viewModel.setUpAgain,
                child: const Text('Try now'),
              ),
          ],
        ),
      ),
    );
  }
}
