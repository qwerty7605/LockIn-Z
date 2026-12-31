import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../settings/view_models/settings_view_model.dart';
import '../app_part.dart';

/// The app's menu on tablets: always there at the side of the pages, so every
/// part of the app is one tap away. Icons with a name of one word below them,
/// all in view on a tablet held on its side too. The last ones, which are
/// rarely needed, are at the bottom.
class SideMenu extends StatelessWidget {
  const SideMenu({super.key, required this.here, required this.onHere});

  /// The part of the app that the page beside it belongs to.
  final AppPart here;

  /// The user tapped [here].
  final VoidCallback onHere;

  /// How tall each part is, where there's room for it.
  static const _tall = 64.0;

  /// The room above the first one, and below the last one.
  static const _end = 8.0;

  static const _nameSize = 12.0;

  /// The names grow with the app's words up to here, as in Material's own bars.
  static const _biggestWords = 1.3;

  static double _scaleOf(TextScaler words) =>
      words.scale(_nameSize) / _nameSize;

  static TextScaler _wordsIn(BuildContext context) =>
      MediaQuery.textScalerOf(context)
          .clamp(minScaleFactor: 1, maxScaleFactor: _biggestWords);

  /// How wide it is, beside what the phone's own bars cover: 80, or more with
  /// bigger words, so that no name is cut.
  static double widthIn(BuildContext context) =>
      (16 + 64 * _scaleOf(_wordsIn(context))).ceilToDouble();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final words = _wordsIn(context);
    // Letters take whole pixels.
    final nameHeight = (16 * _scaleOf(words)).ceilToDouble();
    final fails = context.select<SettingsViewModel, bool>(
      (settings) => settings.backupFails,
    );
    return Material(
      color: colors.surface,
      shape: Border(right: BorderSide(color: colors.outlineVariant)),
      child: SafeArea(
        right: false,
        // Nothing in it moves when the keyboard opens.
        maintainBottomViewPadding: true,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: words),
          child: LayoutBuilder(
            builder: (context, room) {
              const parts = AppPart.values;
              final share = (room.maxHeight - 2 * _end) / parts.length;
              // An icon and its name, close to each other.
              final least = math.max(44.0, nameHeight + 26);
              final height = share.clamp(least, _tall);
              List<Widget> items(Iterable<AppPart> parts) => [
                for (final part in parts)
                  _Item(
                    part,
                    height: height,
                    nameHeight: nameHeight,
                    isHere: part == here,
                    // Settings leads to what's wrong with it.
                    warning: part == AppPart.settings && fails
                        ? "The last backup didn't work"
                        : null,
                    onTap: part == here ? onHere : () => part.open(context),
                  ),
              ];
              final rarelyNeeded = parts.indexOf(AppPart.recentlyDeleted);
              final list = Padding(
                padding: const EdgeInsets.symmetric(vertical: _end),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...items(parts.take(rarelyNeeded)),
                    if (share >= least) const Spacer(),
                    ...items(parts.skip(rarelyNeeded)),
                  ],
                ),
              );
              // Only a small tablet on its side with the biggest words has too
              // little room.
              return share < least ? SingleChildScrollView(child: list) : list;
            },
          ),
        ),
      ),
    );
  }
}

/// A part of the app: its icon, on a tint if it's the one the user is in, and
/// its name.
class _Item extends StatelessWidget {
  const _Item(
    this.part, {
    required this.height,
    required this.nameHeight,
    required this.isHere,
    required this.warning,
    required this.onTap,
  });

  final AppPart part;
  final double height;
  final double nameHeight;
  final bool isHere;

  /// What's wrong in it, if something is.
  final String? warning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // As Material has it, or closer together where there's little room.
    final isTight = height < nameHeight + 40;
    final item = InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      child: SizedBox(
        height: height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: isTight ? 24 : 32,
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: isHere ? colors.secondaryContainer : null,
              ),
              child: Center(
                child: Badge(
                  isLabelVisible: warning != null,
                  child: Icon(
                    part.icon,
                    size: isTight ? 20 : 24,
                    color: isHere ? colors.onSurface : colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            SizedBox(height: isTight ? 2 : 4),
            Text(
              part.shortLabel,
              semanticsLabel: [part.label, ?warning].join('\n'),
              maxLines: 1,
              overflow: TextOverflow.visible,
              softWrap: false,
              style: theme.textTheme.labelMedium?.copyWith(
                fontSize: SideMenu._nameSize,
                height: 16 / SideMenu._nameSize,
                letterSpacing: 0,
                color: colors.onSurface,
                fontWeight: isHere ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          selected: isHere,
          child: part.shortLabel == part.label
              ? item
              : Tooltip(
                  message: part.label,
                  excludeFromSemantics: true,
                  child: item,
                ),
        ),
      ),
    );
  }
}
