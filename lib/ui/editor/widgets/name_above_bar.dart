import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// [bar] with a notebook's [name] above it, for a phone held upright, where
/// the bar's buttons leave no room beside them. The name gets one line, or two
/// if it's long, so it's rarely cut off. Holding it shows the rest then.
///
/// [bar] mustn't be `primary`, as this one makes room for the status bar.
AppBar nameAboveBar(
  BuildContext context, {
  required String name,
  required AppBar bar,
}) {
  const margin = 16.0;
  const above = 4.0;
  final media = MediaQuery.of(context);
  final theme = Theme.of(context);
  final style = (theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge)
      ?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        letterSpacing: 0.1,
        fontWeight: media.boldText ? FontWeight.bold : null,
      );
  final words =
      TextPainter(
        text: TextSpan(text: name.isEmpty ? ' ' : name, style: style),
        textDirection: Directionality.of(context),
        // As app bars limit their titles.
        textScaler: media.textScaler.clamp(maxScaleFactor: 1.34),
        maxLines: 2,
      )..layout(
        maxWidth: math.max(
          0,
          media.size.width - media.padding.horizontal - 2 * margin,
        ),
      );
  final height = words.height;
  final isCut = words.didExceedMaxLines;
  words.dispose();
  final text = Text(
    name,
    style: style,
    maxLines: 2,
    softWrap: true,
    overflow: TextOverflow.ellipsis,
  );
  return AppBar(
    automaticallyImplyLeading: false,
    toolbarHeight: above + height.ceilToDouble(),
    titleSpacing: margin,
    title: Padding(
      padding: const EdgeInsets.only(top: above),
      child: isCut
          ? Tooltip(message: name, excludeFromSemantics: true, child: text)
          : text,
    ),
    // What goes in here may be as high as it likes, which a bar with something
    // at its own bottom, such as the tools, can't be.
    bottom: PreferredSize(
      preferredSize: bar.preferredSize,
      child: SizedBox(height: bar.preferredSize.height, child: bar),
    ),
  );
}
