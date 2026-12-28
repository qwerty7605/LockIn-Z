import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/page_look.dart';
import 'choice_bar.dart';
import 'layout/window_size.dart';

/// The ways a photographed page can look, side by side, to pick one.
class PageLookChoice extends StatelessWidget {
  const PageLookChoice({super.key, required this.look, required this.onPicked});

  /// The look it has now.
  final PageLook look;

  /// Null while it can't be changed.
  final ValueChanged<PageLook>? onPicked;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 480),
      padding: EdgeInsets.symmetric(horizontal: sideMargin(context)),
      child: ChoiceBar(
        choices: {for (final each in PageLook.values) each: each.label},
        picked: look,
        onPicked: onPicked,
      ),
    ),
  );
}

/// The same as [PageLookChoice] in a menu, where there's no room for it.
class PageLookMenu extends StatelessWidget {
  const PageLookMenu({super.key, required this.look, required this.onPicked});

  final PageLook look;
  final ValueChanged<PageLook>? onPicked;

  @override
  Widget build(BuildContext context) => PopupMenuButton<PageLook>(
    tooltip: 'How the page looks',
    icon: const Icon(LucideIcons.wandSparkles),
    enabled: onPicked != null,
    initialValue: look,
    onSelected: onPicked,
    itemBuilder: (context) => [
      for (final each in PageLook.values)
        CheckedPopupMenuItem(
          value: each,
          checked: each == look,
          child: Text(each.label),
        ),
    ],
  );
}
