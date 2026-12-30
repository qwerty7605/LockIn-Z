import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/class_schedule.dart';
import '../../drawing/schedule_options.dart';
import '../../view_models/schedule_view_model.dart';
import '../schedule_thumb.dart';
import 'option_widgets.dart';

/// How the days, the title, the boxes and the lines are laid out.
class LayoutOptions extends StatelessWidget {
  const LayoutOptions({
    super.key,
    required this.schedule,
    required this.thumbs,
  });

  final ClassSchedule schedule;
  final ScheduleThumbs thumbs;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final look = schedule.look;
    final design = look.design;
    void set(ScheduleDesign design, {String? part}) =>
        viewModel.setDesign(design, part: part);
    final aspect = look.size.width / look.size.height;
    final width = (150 * aspect).clamp(68.0, 150.0);
    return OptionList(
      children: [
        OptionGroup(
          title: 'Classes as',
          children: [
            OptionTiles(
              inOneRow: true,
              picked: design.layout.index,
              tileWidth: width,
              children: [
                for (final layout in ScheduleLayout.values)
                  OptionTile(
                    label: layout.label,
                    selected: layout == design.layout,
                    width: width,
                    onTap: () => set(design.copyWith(layout: layout)),
                    child: ScheduleThumb(
                      thumbs: thumbs,
                      schedule: schedule.copyWith(
                        look: look.copyWith(
                          design: design.copyWith(layout: layout),
                        ),
                      ),
                      photo: viewModel.photo,
                      width: width,
                    ),
                  ),
              ],
            ),
          ],
        ),
        OptionGroup(
          title: 'Title',
          children: [
            OptionChips(
              values: ScheduleHeader.values,
              selected: design.header,
              labelOf: (value) => value.label,
              onSelected: (value) => set(design.copyWith(header: value)),
            ),
          ],
        ),
        OptionGroup(
          title: 'Days',
          children: [
            OptionChips(
              values: ScheduleDayNames.values,
              selected: design.dayNames,
              labelOf: (value) => value.label,
              onSelected: (value) => set(design.copyWith(dayNames: value)),
            ),
            if (design.usesDayStyle) ...[
              const SizedBox(height: 8),
              OptionChips(
                values: ScheduleDayStyle.values,
                selected: design.dayStyle,
                labelOf: (value) => value.label,
                onSelected: (value) => set(design.copyWith(dayStyle: value)),
              ),
            ],
            if (design.usesFreeDays)
              OptionSwitch(
                title: 'Also weekdays without classes',
                value: design.freeDays,
                onChanged: (value) => set(design.copyWith(freeDays: value)),
              ),
            if (design.usesFreePeriods)
              OptionSwitch(
                title: 'Free time between classes',
                value: design.freePeriods,
                onChanged: (value) => set(design.copyWith(freePeriods: value)),
              ),
          ],
        ),
        if (design.usesFill)
          OptionGroup(
            title: 'Boxes',
            children: [
              OptionChips(
                values: ScheduleFill.values,
                selected: design.fill,
                labelOf: (value) => value.label,
                onSelected: (value) => set(design.copyWith(fill: value)),
              ),
              if (design.usesAlternate)
                OptionSwitch(
                  title: switch (design.layout) {
                    ScheduleLayout.tabs => 'Tabs left and right in turn',
                    _ => 'Every other one looks different',
                  },
                  value: design.alternate,
                  onChanged: (value) => set(design.copyWith(alternate: value)),
                ),
            ],
          ),
        if (design.usesCorners)
          OptionSlider(
            label: 'Round corners',
            value: design.corners,
            onChanged: (value) =>
                set(design.copyWith(corners: value), part: 'corners'),
            onEnd: viewModel.endPart,
          ),
        if (design.usesBorder)
          OptionGroup(
            title: 'Edges',
            children: [
              OptionChips(
                values: [
                  if (!design.isAlwaysBordered) ScheduleBorder.none,
                  ScheduleBorder.thin,
                  ScheduleBorder.thick,
                ],
                selected:
                    design.isAlwaysBordered &&
                        design.border == ScheduleBorder.none
                    ? ScheduleBorder.thin
                    : design.border,
                labelOf: (value) => value.label,
                onSelected: (value) => set(design.copyWith(border: value)),
              ),
            ],
          ),
        if (design.usesShadow)
          OptionGroup(
            title: 'Shadow',
            children: [
              OptionChips(
                values: ScheduleShadow.values,
                selected: design.shadow,
                labelOf: (value) => value.label,
                onSelected: (value) => set(design.copyWith(shadow: value)),
              ),
            ],
          ),
        if (design.usesLines)
          OptionGroup(
            title: 'Lines',
            children: [
              OptionChips(
                values: [
                  for (final lines in ScheduleLines.values)
                    if (design.isWeek || lines != ScheduleLines.columns) lines,
                ],
                selected: design.lines,
                labelOf: (value) => value.label,
                onSelected: (value) => set(design.copyWith(lines: value)),
              ),
            ],
          ),
        if (design.usesCentered)
          OptionSwitch(
            title: 'Words in the middle',
            value: design.centered,
            onChanged: (value) => set(design.copyWith(centered: value)),
          ),
      ],
    );
  }
}
