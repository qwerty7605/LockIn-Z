import 'package:material_ui/material_ui.dart';

/// How a name is written as the title of a page without room for it in the
/// usual size: small enough for two lines in the bar at the top.
TextStyle smallTitleStyle(BuildContext context) {
  final theme = Theme.of(context);
  return (theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge!)
      .copyWith(fontSize: 14, height: 20 / 14, letterSpacing: 0.1);
}

/// A [name] the user gave, as the title in a page's app bar: in the usual size
/// if it fits on one line, or else smaller, on two. Holding it shows the rest
/// of one that's longer still.
class TitleName extends StatelessWidget {
  const TitleName(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final small = smallTitleStyle(context);
      bool fits(TextStyle style, {required int lines}) {
        final words = TextPainter(
          text: TextSpan(
            text: name,
            style: MediaQuery.boldTextOf(context)
                ? style.copyWith(fontWeight: FontWeight.bold)
                : style,
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: lines,
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !words.didExceedMaxLines;
        words.dispose();
        return fits;
      }

      if (fits(DefaultTextStyle.of(context).style, lines: 1)) {
        return Text(name);
      }
      final text = Text(
        name,
        style: small,
        maxLines: 2,
        softWrap: true,
        overflow: TextOverflow.ellipsis,
      );
      return fits(small, lines: 2)
          ? text
          : Tooltip(message: name, excludeFromSemantics: true, child: text);
    },
  );
}
