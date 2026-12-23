import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/class_schedule.dart';
import '../../drawing/schedule_doodles.dart';
import '../../drawing/schedule_options.dart';
import '../../drawing/schedule_pen.dart';
import '../../view_models/schedule_view_model.dart';
import 'option_widgets.dart';

/// Small drawings around the classes: which, and how many.
class DrawingOptions extends StatelessWidget {
  const DrawingOptions({super.key, required this.schedule});

  final ClassSchedule schedule;

  static const _tileWidth = 80.0;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final design = schedule.look.design;
    return OptionList(
      children: [
        OptionGroup(
          title: 'Around the classes',
          children: [
            OptionTiles(
              picked: design.doodles.index,
              tileWidth: _tileWidth,
              children: [
                for (final doodles in ScheduleDoodles.values)
                  OptionTile(
                    label: doodles.label,
                    selected: doodles == design.doodles,
                    width: _tileWidth,
                    onTap: () => viewModel.setDesign(
                      design.copyWith(
                        doodles: doodles,
                        // Some, if there'd be none.
                        doodleAmount: design.doodleAmount < 0.1
                            ? 0.5
                            : design.doodleAmount,
                      ),
                    ),
                    child: doodles == ScheduleDoodles.none
                        ? Container(
                            width: _tileWidth,
                            height: _tileWidth,
                            color: Color(design.colors.paper),
                            child: Icon(
                              LucideIcons.ban,
                              color: SchedulePen(
                                schedule,
                                const Size.square(100),
                              ).groundMuted,
                            ),
                          )
                        : RepaintBoundary(
                            child: CustomPaint(
                              size: const Size.square(_tileWidth),
                              painter: _SamplePainter(
                                design.copyWith(doodles: doodles),
                              ),
                            ),
                          ),
                  ),
              ],
            ),
            if (design.usesDoodles) ...[
              const SizedBox(height: 8),
              OptionSlider(
                label: 'How many',
                value: design.doodleAmount,
                onChanged: (value) => viewModel.setDesign(
                  design.copyWith(doodleAmount: value),
                  part: 'doodleAmount',
                ),
                onEnd: viewModel.endPart,
              ),
              OptionSwitch(
                title: 'Only lines, as drawn with a pen',
                value: design.doodleLines,
                onChanged: (value) =>
                    viewModel.setDesign(design.copyWith(doodleLines: value)),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.design);

  final ScheduleDesign design;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = SchedulePen(
      ClassSchedule(
        id: '',
        look: ScheduleLook(design: design),
      ),
      size,
    );
    canvas.drawRect(Offset.zero & size, Paint()..color = pen.ground.first);
    paintDoodleSample(canvas, size, pen);
  }

  @override
  bool shouldRepaint(_SamplePainter oldDelegate) =>
      oldDelegate.design != design;
}
