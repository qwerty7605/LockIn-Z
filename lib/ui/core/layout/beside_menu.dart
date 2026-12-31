import 'package:flutter/widgets.dart';

/// What a page knows of the app's menu, which is at its side on tablets. Its
/// `MediaQuery` has only the room that the menu leaves it.
class BesideMenu extends InheritedWidget {
  const BesideMenu({
    super.key,
    required this.isShown,
    required this.tappedAgain,
    required super.child,
  });

  /// Whether the menu is at its side. It's in the way of nothing then, and
  /// what's in it needn't be on the page too.
  final bool isShown;

  /// Tells when the user taps the part of the app that they're in.
  final Listenable tappedAgain;

  static BesideMenu? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BesideMenu>();

  /// Whether the menu is beside the page that [context] is on.
  static bool isShownTo(BuildContext context) =>
      maybeOf(context)?.isShown ?? false;

  @override
  bool updateShouldNotify(BesideMenu oldWidget) =>
      isShown != oldWidget.isShown || tappedAgain != oldWidget.tappedAgain;
}
