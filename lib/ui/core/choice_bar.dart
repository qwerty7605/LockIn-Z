import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Two to five choices side by side, one of which is picked: Week, Month or
/// Year. They fill the width in equal parts, and nothing moves or changes
/// size when another is picked; only the fill does. Words too big for their
/// part are all made smaller alike, instead of some going on a second line.
class ChoiceBar<T extends Object> extends StatelessWidget {
  const ChoiceBar({
    super.key,
    required this.choices,
    required this.picked,
    required this.onPicked,
  });

  /// What to pick from, in order, with its words.
  final Map<T, String> choices;
  final T picked;

  /// Null while nothing can be picked.
  final ValueChanged<T>? onPicked;

  /// Beside the words in each part, at least.
  static const _padding = 8.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = Theme.of(context).textTheme.labelLarge!;
      final scaler = MediaQuery.textScalerOf(context);
      var widest = 0.0;
      for (final words in choices.values) {
        final painter = TextPainter(
          text: TextSpan(text: words, style: style),
          textScaler: scaler,
          textDirection: Directionality.of(context),
          maxLines: 1,
        )..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      // One more for the lines between the parts.
      final room = constraints.maxWidth / choices.length - 2 * _padding - 2;
      final size = style.fontSize!;
      final fits = widest <= room || room <= 0 ? 1.0 : room / widest;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: fits == 1
              ? scaler
              : TextScaler.linear(scaler.scale(size) / size * fits),
        ),
        child: SegmentedButton<T>(
          expandedInsets: EdgeInsets.zero,
          showSelectedIcon: false,
          style: ButtonStyle(
            textStyle: WidgetStatePropertyAll(style),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: _padding),
            ),
          ),
          segments: [
            for (final MapEntry(key: value, value: words) in choices.entries)
              ButtonSegment(
                value: value,
                label: Text(words, maxLines: 1, softWrap: false),
              ),
          ],
          selected: {picked},
          onSelectionChanged: onPicked == null
              ? null
              : (now) => onPicked!(now.single),
        ),
      );
    },
  );
}
