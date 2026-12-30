import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Whether the icons of a notebook's bars have their names under them, as the
/// user set it, for the [NamedButton]s below this.
class IconNames extends InheritedWidget {
  const IconNames({super.key, required this.areShown, required super.child});

  final bool areShown;

  /// False where no notebook says so.
  static bool shownIn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IconNames>()?.areShown ??
      false;

  @override
  bool updateShouldNotify(IconNames old) => areShown != old.areShown;
}

/// Gives all the names in [child], a bar of buttons as wide as [width], one
/// size: the usual one, or a smaller one that the longest of [names] fits.
class EvenNames extends StatelessWidget {
  const EvenNames({
    super.key,
    required this.names,
    required this.width,
    required this.child,
  });

  final List<String> names;
  final double width;
  final Widget child;

  /// How wide each name is for letters of size 1, in the phone's font.
  static final _widths = <(String?, FontWeight?, String), double>{};

  static double _widthOf(String name, TextStyle style) =>
      _widths[(style.fontFamily, style.fontWeight, name)] ??= () {
        final painter = TextPainter(
          text: TextSpan(text: name, style: style.copyWith(fontSize: 100)),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        final width = painter.width / 100;
        painter.dispose();
        return width;
      }();

  @override
  Widget build(BuildContext context) {
    final style = _NameSize.styleOf(context);
    final longest = names
        .map((name) => _widthOf(name, style))
        .fold(0.01, math.max);
    return _NameSize(
      size: math.min(
        _NameSize.usual(context),
        (width - 2 * NamedIcon._margin) / longest,
      ),
      child: child,
    );
  }
}

/// How big the letters of the names below this are.
class _NameSize extends InheritedWidget {
  const _NameSize({required this.size, required super.child});

  final double size;

  /// As in the bars of other apps, and bigger for whoever reads big text, as
  /// far as the bars stay as high as they are.
  static double usual(BuildContext context) =>
      math.min(MediaQuery.textScalerOf(context).scale(10), 13);

  static TextStyle styleOf(BuildContext context) => TextStyle(
    fontFamily: Theme.of(context).textTheme.labelSmall?.fontFamily,
    fontSize:
        context.dependOnInheritedWidgetOfExactType<_NameSize>()?.size ??
        usual(context),
    height: 1.3,
    letterSpacing: 0,
    // Phones can have all their text bold.
    fontWeight: MediaQuery.boldTextOf(context)
        ? FontWeight.bold
        : FontWeight.w500,
  );

  @override
  bool updateShouldNotify(_NameSize old) => size != old.size;
}

/// An icon of a notebook's bars that does something, with its [name] under it
/// where [IconNames] are shown. It's as high with it as without.
class NamedButton extends StatelessWidget {
  const NamedButton({
    super.key,
    required this.label,
    String? name,
    required this.icon,
    this.pickedIcon,
    this.picked,
    this.isFilled = false,
    required this.onPressed,
  }) : name = name ?? label;

  /// What it does, for screen readers and whoever holds it.
  final String label;

  /// The same in a word or two, as there's little room under an icon.
  final String name;
  final Widget icon;

  /// Shown in place of [icon] while it's picked, if that looks different.
  final Widget? pickedIcon;

  /// Whether what it switches on is on; null if it isn't a switch.
  final bool? picked;

  /// Whether it has a background while it's picked, as tools have.
  final bool isFilled;

  /// Null when it can't be pressed now.
  final VoidCallback? onPressed;

  /// How wide and high it is, unless its place says otherwise.
  static const size = 48.0;

  /// How a button with a [NamedIcon] looks: as big as one without a name, and
  /// round only behind its icon.
  static final style = ButtonStyle(
    fixedSize: const WidgetStatePropertyAll(Size.square(size)),
    padding: const WidgetStatePropertyAll(EdgeInsets.zero),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final named = IconNames.shownIn(context);
    final isPicked = picked ?? false;
    final icon = isPicked ? pickedIcon ?? this.icon : this.icon;
    final foreground = !isFilled
        ? null
        : WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colors.onSurface.withValues(alpha: 0.38)
                : states.contains(WidgetState.selected)
                ? colors.onSecondaryContainer
                : colors.onSurfaceVariant,
          );
    if (named) {
      return IconButton(
        tooltip: label,
        isSelected: picked,
        style: style.copyWith(foregroundColor: foreground),
        onPressed: onPressed,
        icon: NamedIcon(
          name: name,
          icon: icon,
          background: isFilled && isPicked ? colors.secondaryContainer : null,
          isOff: onPressed == null,
        ),
      );
    }
    return IconButton(
      tooltip: label,
      isSelected: picked,
      // Leaves the icon its room where buttons are narrow.
      padding: isFilled ? EdgeInsets.zero : null,
      style: !isFilled
          ? null
          : ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? colors.secondaryContainer
                    : null,
              ),
              foregroundColor: foreground,
            ),
      onPressed: onPressed,
      icon: icon,
    );
  }
}

/// [icon] with its [name] under it, for a button that isn't a [NamedButton],
/// such as one that opens a menu.
class NamedIcon extends StatelessWidget {
  const NamedIcon({
    super.key,
    required this.name,
    required this.icon,
    this.background,
    this.isOff = false,
  });

  final String name;
  final Widget icon;

  /// Behind the icon alone, so that the name is easy to read.
  final Color? background;

  /// Whether the button can't be pressed now.
  final bool isOff;

  static const _iconHeight = 28.0;
  static const _margin = 1.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: _iconHeight,
            alignment: Alignment.center,
            decoration: background == null
                ? null
                : ShapeDecoration(
                    color: background,
                    shape: const StadiumBorder(),
                  ),
            child: icon,
          ),
          // Its button says it already. One that doesn't fit in a bar that
          // has no [EvenNames] gets smaller rather than cut off.
          ExcludeSemantics(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name,
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: _NameSize.styleOf(
                  context,
                ).copyWith(color: isOff ? text.withValues(alpha: 0.38) : text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
