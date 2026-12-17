import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/shape_kind.dart';
import '../ink/shapes.dart';
import '../view_models/editor_view_model.dart';

/// Shows the shape the shapes tool draws, and opens all of them to pick
/// another.
class ShapePicker extends StatelessWidget {
  const ShapePicker({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Choose a shape',
    child: OutlinedButton(
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: SafeArea(top: false, child: ShapeGrid(viewModel: viewModel)),
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShapeIcon(viewModel.shape),
          const SizedBox(width: 8),
          Text(viewModel.shape.label),
          const SizedBox(width: 4),
          const Icon(LucideIcons.chevronDown, size: 18),
        ],
      ),
    ),
  );
}

/// All the shapes, by group. Picking one closes the sheet they're in.
class ShapeGrid extends StatelessWidget {
  const ShapeGrid({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in ShapeGroup.values) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(
              group.label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Wrap(
            children: [
              for (final kind in ShapeKind.values)
                if (kind.group == group)
                  IconButton(
                    tooltip: kind.label,
                    isSelected: kind == viewModel.shape,
                    icon: ShapeIcon(kind),
                    style: ButtonStyle(
                      minimumSize: const WidgetStatePropertyAll(Size(52, 48)),
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? colors.secondaryContainer
                            : null,
                      ),
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? colors.onSecondaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                    onPressed: () {
                      viewModel.setShape(kind);
                      Navigator.pop(context);
                    },
                  ),
            ],
          ),
        ],
      ],
    );
  }
}

/// [kind], drawn small just as the shapes tool draws it.
class ShapeIcon extends StatelessWidget {
  const ShapeIcon(this.kind, {super.key});

  final ShapeKind kind;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(28),
    painter: _ShapeIconPainter(
      kind,
      IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface,
    ),
  );
}

class _ShapeIconPainter extends CustomPainter {
  const _ShapeIconPainter(this.kind, this.color);

  final ShapeKind kind;
  final Color color;

  /// Shapes are drawn this many times larger and shrunk, so that arrows'
  /// heads, which don't shrink with them, don't fill the icon.
  static const _shrink = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size * _shrink).deflate(4);
    final (from, to) = switch (kind) {
      ShapeKind.line ||
      ShapeKind.arrow ||
      ShapeKind.doubleArrow ||
      ShapeKind.elbowArrow => (box.bottomLeft, box.topRight),
      ShapeKind.curvedArrow => (
        box.bottomLeft - const Offset(0, 12),
        box.bottomRight - const Offset(0, 12),
      ),
      ShapeKind.wave ||
      ShapeKind.zigzag ||
      ShapeKind.numberLine ||
      ShapeKind.resistor => (box.centerLeft, box.centerRight),
      ShapeKind.spring => (
        box.centerLeft + const Offset(0, 6),
        box.centerRight + const Offset(0, 6),
      ),
      // Wider than they're high, or the other way round, in real life.
      ShapeKind.rectangle ||
      ShapeKind.roundedRectangle ||
      ShapeKind.ellipse ||
      ShapeKind.parallelogram ||
      ShapeKind.trapezoid ||
      ShapeKind.pill ||
      ShapeKind.venn ||
      ShapeKind.infinity ||
      ShapeKind.cloud ||
      ShapeKind.bellCurve ||
      ShapeKind.semicircle ||
      ShapeKind.blockArrow ||
      ShapeKind.doubleBlockArrow ||
      ShapeKind.sineCurve => (
        box.topLeft + Offset(0, box.height * 0.2),
        box.bottomRight - Offset(0, box.height * 0.2),
      ),
      ShapeKind.bracket ||
      ShapeKind.brace ||
      ShapeKind.testTube ||
      ShapeKind.lens => (
        box.topLeft + Offset(box.width * 0.3, 0),
        box.bottomRight - Offset(box.width * 0.3, 0),
      ),
      ShapeKind.cylinder || ShapeKind.drop || ShapeKind.crescent => (
        box.topLeft + Offset(box.width * 0.18, 0),
        box.bottomRight - Offset(box.width * 0.18, 0),
      ),
      _ => (box.topLeft, box.bottomRight),
    };
    final points = shapePoints(kind, from, to, width: 2);
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (final point in points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    canvas
      ..scale(1 / _shrink)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * _shrink
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_ShapeIconPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
