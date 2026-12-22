import 'package:material_ui/material_ui.dart';

/// A screen's name in its app bar, smaller where the buttons beside it leave
/// too little room, as on narrow phones, rather than cut off.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(name),
  );
}
