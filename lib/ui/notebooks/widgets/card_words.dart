import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The words under the picture of a card in the grid: a [name] on up to two
/// lines, a line [about] it, and the button of its [menu]. They take as much
/// room for a short name, so all the cards' pictures are as big.
class CardWords extends StatelessWidget {
  const CardWords({
    super.key,
    required this.name,
    required this.about,
    required this.menu,
  });

  final String name;
  final String about;
  final Widget menu;

  static const _nameLines = 2;
  static const _aboveAndBelow = 4.0;

  /// How high they are, with letters as big as the user has them.
  static double heightIn(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    double line(TextStyle style) =>
        scaler.scale(style.fontSize!) * style.height!;
    return 2 * _aboveAndBelow +
        math.max(
          kMinInteractiveDimension,
          _nameLines * line(texts.titleSmall!) + line(texts.bodySmall!),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: heightIn(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          12,
          _aboveAndBelow,
          0,
          _aboveAndBelow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: _nameLines,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    about,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            menu,
          ],
        ),
      ),
    );
  }
}
