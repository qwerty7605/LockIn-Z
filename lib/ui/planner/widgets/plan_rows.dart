import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// What reminds of something in [PlanRows]: an icon over when it does.
typedef PlanRowReminder = ({IconData icon, String label, List<String> when});

/// Something planned, for [PlanRows].
@immutable
class PlanRow {
  const PlanRow({
    required this.when,
    this.then,
    required this.color,
    required this.title,
    this.about = '',
    this.note = '',
    this.isCrossedOut = false,
    this.isOff = false,
    this.reminder,
    this.link,
    this.end,
    required this.onTap,
  });

  /// When it is, and what goes under that, such as when it ends.
  final String when;
  final String? then;

  /// The color of the thin bar beside it.
  final Color color;
  final String title;

  /// What it is, and what the user wrote about it.
  final String about;
  final String note;

  /// Whether it's done or off.
  final bool isCrossedOut;

  /// Whether it doesn't happen.
  final bool isOff;
  final PlanRowReminder? reminder;

  /// A button under the words, such as for its notebook.
  final Widget? link;

  /// A box to tick, or an icon, after everything else.
  final Widget? end;
  final VoidCallback onTap;
}

/// What's planned, a row each, in columns: when it is, what it is, and when
/// it reminds. Each column is as wide as the widest thing in it, so they
/// line up. With too little room, as with very big words, a row has its
/// parts under each other instead.
class PlanRows extends StatelessWidget {
  const PlanRows(this.rows, {super.key, this.alongside = const []});

  final List<PlanRow> rows;

  /// The rows of another list on the page. Where there's room, the first
  /// column is as wide as that one's, so the two lists line up.
  final List<PlanRow> alongside;

  static const _side = 16.0;
  static const _gap = 12.0;
  static const _bar = 4.0;

  /// How wide a box to tick is, with the room around it to tap.
  static const _end = 48.0;
  static const _icon = 18.0;

  /// The least room for the words of a row before its parts go under each
  /// other.
  static const _leastForWords = 104.0;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final styles = _Styles(Theme.of(context));
    double widthOfWhen(List<PlanRow> rows) => math.max(
      _widest(context, rows.map((row) => row.when), styles.when),
      _widest(context, rows.map((row) => row.then ?? ''), styles.small),
    );
    final own = widthOfWhen(rows);
    final shared = math.max(own, widthOfWhen(alongside));
    final reminders = [for (final row in rows) ?row.reminder];
    final reminderWidth = reminders.isEmpty
        ? 0.0
        : math.max(
            _icon,
            _widest(
              context,
              reminders.expand((reminder) => reminder.when),
              styles.small,
            ),
          );
    final hasEnd = rows.any((row) => row.end != null);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final forWords =
              constraints.maxWidth -
              (_side + _gap + _bar + _gap) -
              (reminders.isEmpty ? 0 : _gap + reminderWidth) -
              (hasEnd ? _end : _side);
          final least = MediaQuery.textScalerOf(context).scale(_leastForWords);
          // None of them when there's no room for columns.
          final whenWidth = [
            shared,
            own,
          ].where((width) => forWords - width >= least).firstOrNull;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, row) in rows.indexed) ...[
                if (index > 0)
                  const Divider(height: 1, indent: _side, endIndent: _side),
                _Row(
                  row: row,
                  styles: styles,
                  whenWidth: whenWidth,
                  reminderWidth: reminders.isEmpty ? null : reminderWidth,
                  hasEnd: hasEnd,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// How wide the widest of [words] is in [style].
  static double _widest(
    BuildContext context,
    Iterable<String> words,
    TextStyle style,
  ) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    var widest = 0.0;
    for (final each in words) {
      painter
        ..text = TextSpan(
          text: each,
          style: MediaQuery.boldTextOf(context)
              ? style.merge(const TextStyle(fontWeight: FontWeight.bold))
              : style,
        )
        ..layout();
      widest = math.max(widest, painter.width);
    }
    painter.dispose();
    return widest.ceilToDouble();
  }
}

/// The styles of the words in a row.
class _Styles {
  _Styles(ThemeData theme)
    : quiet = theme.colorScheme.onSurfaceVariant,
      when = theme.textTheme.bodyMedium!.copyWith(fontFeatures: _even),
      small = theme.textTheme.bodySmall!.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontFeatures: _even,
      ),
      title = theme.textTheme.titleSmall!;

  /// Every digit as wide as the others, so times line up.
  static const _even = [FontFeature.tabularFigures()];

  final Color quiet;
  final TextStyle when;
  final TextStyle small;
  final TextStyle title;
}

class _Row extends StatelessWidget {
  const _Row({
    required this.row,
    required this.styles,
    required this.whenWidth,
    required this.reminderWidth,
    required this.hasEnd,
  });

  final PlanRow row;
  final _Styles styles;

  /// How wide the first column is; null when its words go over the title.
  final double? whenWidth;

  /// How wide the reminders' column is; null when nothing reminds.
  final double? reminderWidth;
  final bool hasEnd;

  @override
  Widget build(BuildContext context) {
    final whenStyle = row.isOff
        ? styles.when.copyWith(color: styles.quiet)
        : styles.when;
    final reminder = row.reminder;
    return InkWell(
      onTap: row.onTap,
      child: Padding(
        padding: EdgeInsets.only(
          left: PlanRows._side,
          right: hasEnd ? 0 : PlanRows._side,
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (whenWidth case final width?) ...[
                SizedBox(
                  width: width,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row.when, maxLines: 1, style: whenStyle),
                        if (row.then case final then?)
                          Text(then, maxLines: 1, style: styles.small),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: PlanRows._gap),
              ],
              Container(
                width: PlanRows._bar,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: row.color.withValues(alpha: row.isOff ? 0.3 : 1),
                  borderRadius: const BorderRadius.all(
                    Radius.circular(PlanRows._bar / 2),
                  ),
                ),
              ),
              const SizedBox(width: PlanRows._gap),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (whenWidth == null)
                        Text(
                          [row.when, ?row.then].join(' – '),
                          style: styles.small,
                        ),
                      Text(
                        row.title,
                        style: styles.title.copyWith(
                          color: row.isOff ? styles.quiet : null,
                          decoration: row.isCrossedOut
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (row.about.isNotEmpty)
                        Text(
                          row.about,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: styles.small,
                        ),
                      if (row.note.isNotEmpty)
                        Text(
                          row.note,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: styles.small,
                        ),
                      if (whenWidth == null && reminder != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            children: [
                              _icon(reminder),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  reminder.when.join(', '),
                                  style: styles.small,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ?row.link,
                    ],
                  ),
                ),
              ),
              if ((whenWidth, reminderWidth) case (_?, final width?)) ...[
                const SizedBox(width: PlanRows._gap),
                SizedBox(
                  width: width,
                  child: reminder == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _icon(reminder),
                              const SizedBox(height: 2),
                              for (final line in reminder.when)
                                Text(line, maxLines: 1, style: styles.small),
                            ],
                          ),
                        ),
                ),
              ],
              if (hasEnd)
                SizedBox(
                  width: PlanRows._end,
                  child: Center(child: row.end),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _icon(PlanRowReminder reminder) => Icon(
    reminder.icon,
    size: PlanRows._icon,
    color: styles.quiet,
    semanticLabel: reminder.label,
  );
}
