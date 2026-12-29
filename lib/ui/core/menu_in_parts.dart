import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'menu_label.dart';

/// The lines of a popup menu that would be too long with all of them in one
/// list. Some are in parts, and a [MenuPart] is the line that opens one: its
/// lines come in the place of the menu, under its name, which leads back.
///
/// It's the only entry of its menu, and as wide whatever it shows:
/// `constraints: MenuInParts.width`.
class MenuInParts<T> extends PopupMenuEntry<T> {
  const MenuInParts({super.key, required this.lines});

  static const width = BoxConstraints.tightFor(width: 264);

  final List<PopupMenuEntry<T>> lines;

  // Only for menus that open at the line picked last.
  @override
  double get height => kMinInteractiveDimension;

  @override
  bool represents(T? value) => false;

  @override
  State<MenuInParts<T>> createState() => _MenuInPartsState<T>();
}

class _MenuInPartsState<T> extends State<MenuInParts<T>> {
  /// The part shown instead of the menu.
  MenuPart<T>? _open;

  void _show(MenuPart<T>? part) {
    setState(() => _open = part);
    // From its first line, however far down the other was.
    Scrollable.maybeOf(context)?.position.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    return AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        // The menu's lines and the part's aren't the same ones.
        key: ValueKey(open?.name),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: open == null
            ? widget.lines
            : [
                _PartName<T>(open.name),
                const PopupMenuDivider(),
                ...open.lines,
              ],
      ),
    );
  }
}

/// The line of a [MenuInParts] that opens [lines].
class MenuPart<T> extends PopupMenuItem<T> {
  MenuPart({
    super.key,
    required IconData icon,
    required this.name,
    required this.lines,
    super.enabled,
  }) : super(
         child: Row(
           children: [
             Expanded(child: MenuLabel(icon, name)),
             const SizedBox(width: 12),
             const Icon(LucideIcons.chevronRight, size: 20),
           ],
         ),
       );

  final String name;
  final List<PopupMenuEntry<T>> lines;

  @override
  PopupMenuItemState<T, MenuPart<T>> createState() => _MenuPartState<T>();
}

class _MenuPartState<T> extends PopupMenuItemState<T, MenuPart<T>> {
  @override
  void handleTap() =>
      context.findAncestorStateOfType<_MenuInPartsState<T>>()?._show(widget);
}

/// The first line of a part, which goes back to the menu.
class _PartName<T> extends PopupMenuItem<T> {
  _PartName(String name)
    : super(
        child: Semantics(
          hint: 'Back to the menu',
          child: MenuLabel(LucideIcons.chevronLeft, name),
        ),
      );

  @override
  PopupMenuItemState<T, _PartName<T>> createState() => _PartNameState<T>();
}

class _PartNameState<T> extends PopupMenuItemState<T, _PartName<T>> {
  @override
  void handleTap() =>
      context.findAncestorStateOfType<_MenuInPartsState<T>>()?._show(null);
}
