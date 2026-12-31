import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'beside_menu.dart';

/// Material 3 window size classes, used to switch between phone and tablet
/// layouts.
enum WindowSize {
  /// Phones in portrait: narrower than 600 dp.
  compact,

  /// Small tablets and phones in landscape: 600 to 839 dp.
  medium,

  /// Tablets and larger: 840 dp and wider.
  expanded;

  static WindowSize fromWidth(double width) {
    if (width < 600) return compact;
    if (width < 840) return medium;
    return expanded;
  }

  static WindowSize of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);
}

/// Whether the app has a tablet's screen, however it's held, or a window as
/// big. The app's menu is beside its pages there, which takes some of their
/// width, but none of this.
bool isTablet(BuildContext context) =>
    BesideMenu.isShownTo(context) ||
    MediaQuery.sizeOf(context).shortestSide >= 600;

/// What to call the device in text, however it's held.
String deviceName(BuildContext context) =>
    isTablet(context) ? 'tablet' : 'phone';

/// A picture of the device, as [deviceName] calls it.
IconData deviceIcon(BuildContext context) =>
    isTablet(context) ? LucideIcons.tablet : LucideIcons.smartphone;

/// The room at each side of a screen, as Material has it: 16 on phones and 24
/// on tablets.
double sideMargin(BuildContext context) =>
    WindowSize.of(context) == WindowSize.compact ? 16 : 24;

/// The room around a page that scrolls: [sideMargin] at both sides, and on a
/// wide screen as much more as leaves a column in the middle, as long lines
/// are hard to read. Clear of the phone's own bars, but for the one at the
/// top, which is under the app's.
EdgeInsets columnMargins(BuildContext context) {
  final bars = MediaQuery.paddingOf(context);
  final margin = sideMargin(context);
  final middle = (MediaQuery.sizeOf(context).width - _columnWidth) / 2;
  // Only a little more would look like a mistake, under a title that has the
  // margin.
  final least = middle < margin + 8 ? margin : middle;
  return EdgeInsets.fromLTRB(
    math.max(least, bars.left + margin),
    0,
    math.max(least, bars.right + margin),
    bars.bottom,
  );
}

/// [columnMargins] for a page of rows, which have 16 of their own at both
/// sides, so they can be tapped beside their words too.
EdgeInsets rowMargins(BuildContext context) =>
    columnMargins(context) - const EdgeInsets.symmetric(horizontal: 16);

/// The room around such a row that ends in a button without a frame or in a
/// box to tick. They have 12 of their own around what's seen of them, which
/// then ends where the other rows do.
const rowWithButton = EdgeInsetsDirectional.only(start: 16, end: 4);

/// The room around such a row that starts with a box to tick or a circle to
/// pick, which have 11 of their own there.
const rowFromChoice = EdgeInsetsDirectional.only(start: 16 - 11, end: 16);

/// How wide a page's column is at most.
const _columnWidth = 668.0;

/// How much of the bottom of a screen or sheet is under the phone's own
/// buttons, or its keyboard: room to leave under the last thing there.
double coveredBottom(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom +
    MediaQuery.viewInsetsOf(context).bottom;
