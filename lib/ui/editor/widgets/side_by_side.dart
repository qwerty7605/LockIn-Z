import 'package:material_ui/material_ui.dart';

import '../../../domain/models/side_by_side.dart';
import '../../core/layout/window_size.dart';
import 'pen_watch.dart';

/// What an open notebook knows of the screen it's on, which it may share with
/// another one.
class SideBySide extends InheritedWidget {
  const SideBySide({
    super.key,
    required this.screen,
    required this.pens,
    this.onOpenAnother,
    this.shared,
    required super.child,
  });

  /// How wide the whole screen is.
  final WindowSize screen;

  /// Where pens are, on every open notebook.
  final PenWatch pens;

  /// Lets the user pick a notebook to open beside this one; null if there is
  /// one already.
  final VoidCallback? onOpenAnother;

  /// How the notebooks share the screen; null if this one has it to itself.
  final SharedScreen? shared;

  static SideBySide? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SideBySide>();

  @override
  bool updateShouldNotify(SideBySide oldWidget) => true;
}

/// A screen two notebooks share, as one of them sees it.
class SharedScreen {
  const SharedScreen({
    required this.side,
    required this.isHidden,
    required this.isStacked,
    required this.onSwap,
    required this.onClose,
    this.onTurn,
    this.onShowOther,
  });

  /// Which of the two this one is.
  final NotebookSide side;

  /// Whether the other one is shown instead, as there's no room for both.
  final bool isHidden;

  /// Whether they're one above the other rather than side by side.
  final bool isStacked;

  /// Has them trade places.
  final VoidCallback onSwap;

  /// Closes this one, which gives the other the whole screen.
  final VoidCallback onClose;

  /// Puts them the other way than [isStacked] says; null if they don't fit
  /// that way.
  final VoidCallback? onTurn;

  /// Shows the other one instead of this one; null if both show.
  final VoidCallback? onShowOther;
}
