import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// A month of days to pick from, with dots in the colors of each day's
/// entries.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.colorsOn,
    this.dayOffColor,
    required this.onSelected,
    required this.onMoveMonth,
  });

  /// The first day of the month shown.
  final DateTime month;
  final DateTime selected;
  final DateTime today;
  final List<int> Function(DateTime day) colorsOn;

  /// The color to mark a day with when there's no class; null when there is.
  final int? Function(DateTime day)? dayOffColor;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<int> onMoveMonth;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final firstWeekday = localizations.firstDayOfWeekIndex; // 0 is Sunday.
    // Days shown before the 1st, from the week's first day.
    final lead = (month.weekday % 7 - firstWeekday) % 7;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final weeks = ((lead + daysInMonth) / 7).ceil();
    return Column(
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
                  child: _dayCell(
                    context,
                    DateTime(month.year, month.month, week * 7 + i - lead + 1),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _dayCell(BuildContext context, DateTime day) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final inMonth = day.month == month.month;
    final isSelected = day == selected;
    final isToday = day == today;
    final dots = colorsOn(day);
    final dayOff = dayOffColor?.call(day);
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${MaterialLocalizations.of(context).formatFullDate(day)}'
          '${dayOff == null ? '' : ', no class'}'
          '${dots.isEmpty ? '' : ', has plans'}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => onSelected(day),
        radius: 22,
        child: SizedBox(
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? colors.primary
                      : dayOff == null
                      ? null
                      : Color(dayOff).withValues(alpha: 0.22),
                  border: isToday && !isSelected
                      ? Border.all(color: colors.primary, width: 1.5)
                      : null,
                ),
                child: Text(
                  '${day.day}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isSelected
                        ? colors.onPrimary
                        : inMonth
                        ? colors.onSurface
                        : colors.onSurfaceVariant.withValues(alpha: 0.75),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final color in dots)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        color: Color(color),
                        shape: BoxShape.circle,
                      ),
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
