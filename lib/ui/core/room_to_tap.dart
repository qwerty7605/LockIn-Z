import 'package:material_ui/material_ui.dart';

/// Something small to tap in the middle of the room that a finger needs, such
/// as a circle of a color: taps beside it count as well. The room is 48 by 48,
/// the least there should be, or as wide as there's a place for beside others.
class RoomToTap extends StatelessWidget {
  const RoomToTap({
    super.key,
    required this.width,
    required this.onTap,
    this.onLongPress,
    required this.child,
  });

  /// How wide it is beside others, at least that of [child].
  final double width;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;

  static const _room = kMinInteractiveDimension;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    onLongPress: onLongPress,
    radius: _room / 2,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: width,
        maxWidth: _room,
        minHeight: _room,
        maxHeight: _room,
      ),
      child: Center(child: child),
    ),
  );
}
