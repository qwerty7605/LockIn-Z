import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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

/// What to call the device in text, however it's held.
String deviceName(BuildContext context) =>
    _isPhone(context) ? 'phone' : 'tablet';

/// A picture of the device, as [deviceName] calls it.
IconData deviceIcon(BuildContext context) =>
    _isPhone(context) ? LucideIcons.smartphone : LucideIcons.tablet;

bool _isPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).shortestSide < 600;

/// How much of the bottom of a screen or sheet is under the phone's own
/// buttons, or its keyboard: room to leave under the last thing there.
double coveredBottom(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom +
    MediaQuery.viewInsetsOf(context).bottom;
