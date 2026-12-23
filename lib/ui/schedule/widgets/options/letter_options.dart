import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/class_schedule.dart';
import '../../../../domain/models/schedule_font.dart';
import '../../../../domain/models/text_font.dart';
import '../../../fonts/widgets/font_sheet.dart';
import '../../drawing/schedule_options.dart';
import '../../drawing/schedule_pen.dart';
import '../../view_models/schedule_view_model.dart';
import 'option_widgets.dart';

/// The letters of the title and of the rest, and their size.
class LetterOptions extends StatelessWidget {
  const LetterOptions({super.key, required this.schedule});

  final ClassSchedule schedule;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final design = schedule.look.design;
    return OptionList(
      children: [
        if (schedule.look.designWithWords.usesTitleFont)
          OptionGroup(
            title: 'Title',
            children: [
              _Fonts(
                current: design.titleFont,
                onPicked: (font) =>
                    viewModel.setDesign(design.copyWith(titleFont: font)),
              ),
              if (design.usesTitleSize) ...[
                const SizedBox(height: 8),
                OptionSlider(
                  label: 'Size',
                  value: design.titleSize,
                  min: ScheduleDesign.minTextSize,
                  max: ScheduleDesign.maxTextSize,
                  onChanged: (value) => viewModel.setDesign(
                    design.copyWith(titleSize: value),
                    part: 'titleSize',
                  ),
                  onEnd: viewModel.endPart,
                ),
                if (design.usesCapitals)
                  OptionSwitch(
                    title: 'All capitals',
                    value: design.capitals,
                    onChanged: (value) =>
                        viewModel.setDesign(design.copyWith(capitals: value)),
                  ),
              ],
            ],
          ),
        OptionGroup(
          title: 'Classes and times',
          children: [
            _Fonts(
              current: design.textFont,
              onPicked: (font) =>
                  viewModel.setDesign(design.copyWith(textFont: font)),
            ),
            const SizedBox(height: 8),
            OptionSlider(
              label: 'Size',
              value: design.textSize,
              min: ScheduleDesign.minTextSize,
              max: ScheduleDesign.maxTextSize,
              onChanged: (value) => viewModel.setDesign(
                design.copyWith(textSize: value),
                part: 'textSize',
              ),
              onEnd: viewModel.endPart,
            ),
          ],
        ),
        OptionGroup(
          title: 'Days',
          children: [
            if (design.usesTitleDays)
              OptionSwitch(
                title: "In the title's letters",
                value: design.titleDays,
                onChanged: (value) =>
                    viewModel.setDesign(design.copyWith(titleDays: value)),
              ),
            if (design.usesDayCapitals)
              OptionSwitch(
                title: 'All capitals',
                value: design.dayCapitals,
                onChanged: (value) =>
                    viewModel.setDesign(design.copyWith(dayCapitals: value)),
              ),
          ],
        ),
      ],
    );
  }
}

/// The letters to pick from, each named in its own, then the user's fonts.
class _Fonts extends StatelessWidget {
  const _Fonts({required this.current, required this.onPicked});

  final String current;
  final ValueChanged<String> onPicked;

  Future<void> _pickOwn(BuildContext context) async {
    final isOwn = TextFont.fromKey(current) != null;
    final picked = await showFontSheet(
      context,
      current: isOwn ? current : null,
    );
    if (picked == null) return;
    // The app's own font there is the plain one here.
    onPicked(picked.key ?? ScheduleFont.plain);
  }

  @override
  Widget build(BuildContext context) {
    final isOwn = TextFont.fromKey(current) != null;
    final color = Theme.of(context).colorScheme.onSurface;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final font in [
          if (isOwn) ScheduleFont.of(current),
          ...ScheduleFont.all,
        ])
          ChoiceChip(
            label: Text(
              font.label,
              style: SchedulePen.style(
                font.key,
                size: 15,
                color: color,
              ).copyWith(height: 1.3),
            ),
            selected: font.key == current,
            onSelected: (_) => onPicked(font.key),
          ),
        ActionChip(
          avatar: const Icon(LucideIcons.plus),
          label: const Text('More fonts'),
          onPressed: () => _pickOwn(context),
        ),
      ],
    );
  }
}
