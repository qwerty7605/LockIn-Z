import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// A month of days to pick from, with a dot under each day that has
/// something on it. The days of the months before and after that share its
/// weeks are dimmed, each in a gray round of its own, and can't be picked.
/// Swiping it sideways goes to another month, as the arrows do.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.hasPlans,
    this.isDayOff,
    required this.onSelected,
    required this.onMoveMonth,
  });

  /// The first day of the month shown.
  final DateTime month;
  final DateTime selected;
  final DateTime today;

  /// Whether a day has something on it.
  final bool Function(DateTime day) hasPlans;

  /// Whether a day has no class. Only screen readers say it here: the day's
  /// plans show it once it's picked.
  final bool Function(DateTime day)? isDayOff;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<int> onMoveMonth;

  /// How fast a swipe has to be, in logical pixels a second.
  static const _swipe = 200.0;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final firstWeekday = localizations.firstDayOfWeekIndex; // 0 is Sunday.
    // Days shown before the 1st, from the week's first day.
    final lead = (month.weekday % 7 - firstWeekday) % 7;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final weeks = ((lead + daysInMonth) / 7).ceil();
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final speed = details.primaryVelocity ?? 0;
        if (speed.abs() >= _swipe) onMoveMonth(speed < 0 ? 1 : -1);
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(LucideIcons.chevronLeft),
                onPressed: () => onMoveMonth(-1),
              ),
              Expanded(
                child: Text(
                  localizations.formatMonthYear(month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(LucideIcons.chevronRight),
                onPressed: () => onMoveMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      localizations.narrowWeekdays[(firstWeekday + i) % 7],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var week = 0; week < weeks; week++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: switch (week * 7 + i - lead + 1) {
                      final day && >= 1 when day <= daysInMonth => _dayCell(
                        context,
                        DateTime(month.year, month.month, day),
                      ),
                      final day => _otherMonthDay(
                        context,
                        DateTime(month.year, month.month, day),
                      ),
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static const _dot = 5.0;

  /// [day]'s number in a round, with room for a dot under it. There without
  /// one too, so the numbers of a week line up.
  Widget _cell(
    BuildContext context,
    DateTime day, {
    required Color ink,
    Color? fill,
    BoxBorder? border,
    Color? dot,
  }) {
    // Grows with the words, as far as seven of them fit beside each other.
    final round = math.min(MediaQuery.textScalerOf(context).scale(32), 40.0);
    return SizedBox(
      height: round + 16,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: round,
            height: round,
            padding: const EdgeInsets.all(4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: border,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${day.day}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: ink),
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox.square(
            dimension: _dot,
            child: dot == null
                ? null
                : DecoratedBox(
                    key: const ValueKey('dot'),
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// [day] of the month before or after: there to fill up the week. There's
  /// nothing to tap, and nothing for a screen reader to say.
  Widget _otherMonthDay(BuildContext context, DateTime day) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return ExcludeSemantics(
      child: _cell(
        context,
        day,
        ink: ink.withValues(alpha: 0.38),
        fill: ink.withValues(alpha: 0.06),
      ),
    );
  }

  Widget _dayCell(BuildContext context, DateTime day) {
    final colors = Theme.of(context).colorScheme;
    final isSelected = day == selected;
    final hasPlans = this.hasPlans(day);
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${MaterialLocalizations.of(context).formatFullDate(day)}'
          '${isDayOff?.call(day) ?? false ? ', no class' : ''}'
          '${hasPlans ? ', has plans' : ''}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => onSelected(day),
        radius: 22,
        child: _cell(
          context,
          day,
          ink: isSelected ? colors.onPrimary : colors.onSurface,
          fill: isSelected ? colors.primary : null,
          border: day == today && !isSelected
              ? Border.all(color: colors.primary, width: 1.5)
              : null,
          dot: hasPlans ? colors.onSurfaceVariant : null,
        ),
      ),
    );
  }
}
