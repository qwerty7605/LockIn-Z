import 'package:material_ui/material_ui.dart';

/// The room at both sides of what's in a sheet.
const sheetMargin = 24.0;

/// The room around a row of a sheet that ends in a button without a frame or
/// in a box to tick. They have 12 of their own around what's seen of them,
/// which then ends [sheetMargin] from the side.
const sheetRowWithButton = EdgeInsetsDirectional.only(
  start: sheetMargin,
  end: sheetMargin - 12,
);

/// The room around such a row that starts with a color of 28 to tap, which has
/// 10 of its own around it. Its words are [colorTitleGap] from that, so they
/// start as far from the color as from an icon.
const sheetRowWithColor = EdgeInsetsDirectional.only(
  start: sheetMargin - 10,
  end: sheetMargin - 12,
);
const colorTitleGap = 6.0;

/// The room around a row of a sheet that starts with a box to tick or a
/// circle to pick, which have 11 of their own there.
const sheetRowFromChoice = EdgeInsetsDirectional.only(
  start: sheetMargin - 11,
  end: sheetMargin,
);

/// What a sheet of rows is about, above them.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(sheetMargin, 0, sheetMargin, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// Opens a sheet from the bottom of the screen, with what [builder] makes in
/// it, and returns what it's closed with.
///
/// Every sheet of the app is opened here, so they're all alike: with a handle
/// to pull them down by, as high as what's in them needs but clear of the
/// phone's own bar, and with rows as far from both sides as their title,
/// [sheetMargin].
Future<T?> showSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  BoxConstraints? constraints,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  // Without this, sheets are cut off at a little over half the screen.
  isScrollControlled: true,
  useSafeArea: true,
  constraints: constraints,
  builder: (context) => ListTileTheme.merge(
    contentPadding: const EdgeInsets.symmetric(horizontal: sheetMargin),
    child: Builder(builder: builder),
  ),
);
