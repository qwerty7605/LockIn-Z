import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/class_schedule.dart';
import '../../view_models/schedule_view_model.dart';
import 'option_widgets.dart';

/// The picture's size, and the room a phone's wallpaper leaves for the lock
/// screen.
class SizeOptions extends StatelessWidget {
  const SizeOptions({super.key, required this.schedule});

  final ClassSchedule schedule;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final look = schedule.look;
    return OptionList(
      children: [
        OptionGroup(
          title: 'For',
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final size in ScheduleSize.values)
                  OptionTile(
                    label: size.label,
                    labelLines: 2,
                    selected: size == look.size,
                    width: _Shape.width,
                    onTap: () => viewModel.setLook(look.copyWith(size: size)),
                    child: _Shape(size: size),
                  ),
              ],
            ),
          ],
        ),
        if (look.size == ScheduleSize.phone) ...[
          OptionSwitch(
            title: "Room for the lock screen's clock",
            subtitle: 'The clock on the preview only shows where it goes.',
            value: look.clockSpace,
            onChanged: (value) =>
                viewModel.setLook(look.copyWith(clockSpace: value)),
          ),
          OptionSwitch(
            title: "Room for the lock screen's buttons",
            subtitle: 'At the bottom, such as for the flashlight and camera.',
            value: look.buttonSpace,
            onChanged: (value) =>
                viewModel.setLook(look.copyWith(buttonSpace: value)),
          ),
        ],
      ],
    );
  }
}

/// [size]'s shape.
class _Shape extends StatelessWidget {
  const _Shape({required this.size});

  final ScheduleSize size;

  /// All four fit beside each other on a phone.
  static const width = 74.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: width,
      color: scheme.surfaceContainerHigh,
      padding: const EdgeInsets.all(12),
      child: Center(
        child: AspectRatio(
          aspectRatio: size.width / size.height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border.all(color: scheme.onSurfaceVariant, width: 1.5),
              borderRadius: BorderRadius.circular(switch (size) {
                ScheduleSize.phone || ScheduleSize.tablet => 5,
                ScheduleSize.square || ScheduleSize.paper => 1,
              }),
            ),
          ),
        ),
      ),
    );
  }
}
