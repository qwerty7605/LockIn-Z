import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// A month of days to pick from, with dots in the colors of each day's
/// entries. The days of the months before and after that share its weeks
/// are shaded, and can't be picked.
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
                  child: switch (week * 7 + i - lead + 1) {
                    final day && >= 1 when day <= daysInMonth => _dayCell(
                      context,
                      DateTime(month.year, month.month, day),
                    ),
                    final day => _otherMonthDay(
                      context,
                      DateTime(month.year, month.month, day),
                      isFirst: i == 0 || day == daysInMonth + 1,
                      isLast: i == 6 || day == 0,
                    ),
                  },
                ),
            ],
          ),
      ],
    );
  }

  /// How high a day is, with its number's circle and its dots.
  static const _height = 48.0;
  static const _circle = 32.0;
  static const _dot = 5.0;

  /// [day] of the month before or after: there to fill up the week, so it's
  /// dimmed on a shade that days in a row share, from the one that
  /// [isFirst] to the one that [isLast]. There's nothing to tap, and
  /// nothing for a screen reader to say.
  Widget _otherMonthDay(
    BuildContext context,
    DateTime day, {
    required bool isFirst,
    required bool isLast,
  }) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    const corner = Radius.circular(12);
    return ExcludeSemantics(
      child: Container(
        height: _height,
        alignment: Alignment.center,
        // As high up as the numbers with dots under them.
        padding: const EdgeInsets.only(bottom: 2 + _dot),
        decoration: BoxDecoration(
          color: ink.withValues(alpha: 0.06),
          borderRadius: BorderRadius.horizontal(
            left: isFirst ? corner : Radius.zero,
            right: isLast ? corner : Radius.zero,
          ),
        ),
        child: Text(
          '${day.day}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: ink.withValues(alpha: 0.38),
          ),
        ),
      ),
    );
  }

  Widget _dayCell(BuildContext context, DateTime day) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
          height: _height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: _circle,
                height: _circle,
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
                    color: isSelected ? colors.onPrimary : colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              // There without dots too, so the numbers of a week line up.
              SizedBox(
                height: _dot,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final color in dots)
                      Container(
                        width: _dot,
                        height: _dot,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: Color(color),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
