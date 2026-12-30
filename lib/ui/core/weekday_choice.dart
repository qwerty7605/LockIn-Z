import 'package:material_ui/material_ui.dart';

import '../../domain/models/repeat.dart';

/// The days of the week as seven rounds in a row, as in the phone's own alarm
/// clock, from the day its weeks start on. All are the same size, picked or
/// not, on any screen.
class WeekdayChoice extends StatelessWidget {
  const WeekdayChoice({
    super.key,
    required this.picked,
    required this.onChanged,
  });

  /// The days picked, 1 for Monday to 7 for Sunday.
  final Set<int> picked;

  /// Called with a day, and whether it's picked now.
  final void Function(int day, bool on) onChanged;

  /// How big a round is where there's room.
  static const _size = 40.0;

  /// The days of the week, starting where the phone's calendar does.
  static List<int> daysFor(BuildContext context) {
    final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    // It counts from Sunday, 0.
    return [for (var i = 0; i < 7; i++) (first + i + 6) % 7 + 1];
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final day in daysFor(context))
        Expanded(
          child: _Day(
            name: Repeat.weekdayNames[day - 1],
            picked: picked.contains(day),
            onTap: () => onChanged(day, !picked.contains(day)),
          ),
        ),
    ],
  );
}

class _Day extends StatelessWidget {
  const _Day({required this.name, required this.picked, required this.onTap});

  final String name;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.labelMedium?.copyWith(
      color: picked ? colors.onSecondaryContainer : colors.onSurfaceVariant,
    );
    return Semantics(
      button: true,
      selected: picked,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          height: 48,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: WeekdayChoice._size,
                ),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: picked ? colors.secondaryContainer : null,
                      border: Border.all(
                        color: picked ? colors.primary : colors.outlineVariant,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      // Every round holds all the names and shows its own:
                      // where they don't fit, they get smaller alike.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: IndexedStack(
                          alignment: Alignment.center,
                          index: Repeat.weekdayNames.indexOf(name),
                          children: [
                            for (final name in Repeat.weekdayNames)
                              Text(name.substring(0, 3), style: style),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
