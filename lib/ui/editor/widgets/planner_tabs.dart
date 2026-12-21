import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/planner_template.dart';
import '../../../routing/routes.dart';
import '../../core/readable_color.dart';
import '../view_models/editor_view_model.dart';

/// Tabs down the side of a planner notebook: today, the year, and each
/// month, and a button to plan something on the page's day. A binder
/// planner prints its own tabs, so it only gets today and the button; an
/// undated one has neither.
class PlannerTabs extends StatelessWidget {
  const PlannerTabs({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tabs = viewModel.plannerHasTabs
        ? const <({String label, int index, PlannerTemplate template})>[]
        : viewModel.plannerTabs;
    final dated = viewModel.plannerIsDated;
    final day = viewModel.plannerDay;
    final current = viewModel.pages.isEmpty
        ? null
        : viewModel.pages[viewModel.currentPage].paper.template;
    bool isCurrent(PlannerTemplate template) =>
        current != null &&
        (template.kind == PlannerPageKind.year
            ? current.kind == PlannerPageKind.year
            : current.kind != PlannerPageKind.year &&
                  template.covers(
                    // A week belongs to the month most of its days are in.
                    current.kind == PlannerPageKind.week
                        ? current.date.add(const Duration(days: 3))
                        : current.date,
                  ));
    Widget tab(
      String label,
      bool selected,
      VoidCallback onTap, {
      Color? tint,
    }) => Material(
      color: selected
          ? (tint ?? colors.primary)
          : colors.surfaceContainerHigh.withValues(alpha: 0.92),
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
      child: InkWell(
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 30,
          child: Center(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected
                    ? textOn(tint ?? colors.primary)
                    : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : null,
              ),
            ),
          ),
        ),
      ),
    );
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (dated)
            Tooltip(
              message: 'Today',
              child: tab(
                'Today',
                false,
                () => viewModel.showPlannerPage(
                  PlannerPageKind.day,
                  DateTime.now(),
                ),
              ),
            ),
          const SizedBox(height: 6),
          for (final (:label, index: _, :template) in tabs) ...[
            tab(
              label,
              isCurrent(template),
              () => viewModel.showPlannerPage(template.kind, template.date),
              tint: Color(template.accent),
            ),
            const SizedBox(height: 2),
          ],
          const SizedBox(height: 6),
          if (dated)
            Tooltip(
              message: 'Plan something on this day',
              child: Material(
                color: colors.primaryContainer,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(10),
                ),
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(10),
                  ),
                  onTap: () {
                    final date = day ?? DateTime.now();
                    context.push(
                      Uri(
                        path: Routes.plannerPath,
                        queryParameters: {
                          'day':
                              '${date.year.toString().padLeft(4, '0')}-'
                              '${date.month.toString().padLeft(2, '0')}-'
                              '${date.day.toString().padLeft(2, '0')}',
                        },
                      ).toString(),
                    );
                  },
                  child: SizedBox(
                    width: 44,
                    height: 36,
                    child: Icon(
                      LucideIcons.calendarPlus,
                      size: 20,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
