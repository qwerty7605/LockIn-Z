import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/class_schedule.dart';
import '../../drawing/schedule_options.dart';
import '../../view_models/schedule_view_model.dart';
import 'option_widgets.dart';

/// The words on the picture, and what it says about each class.
class WordOptions extends StatelessWidget {
  const WordOptions({super.key, required this.schedule});

  final ClassSchedule schedule;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final look = schedule.look;
    final design = look.design;
    final heading = look.heading ?? design.heading;
    final hasTitle = design.header != ScheduleHeader.none;
    return OptionList(
      children: [
        const SizedBox(height: 12),
        if (hasTitle) ...[
          _Words(
            label: 'Title',
            // Without one, the schedule's name takes its place.
            hint: schedule.title,
            words: heading,
            onChanged: (words) => viewModel.setLook(
              look.copyWith(heading: words),
              part: 'heading',
            ),
          ),
          if (heading.isNotEmpty || look.subtitle != null)
            _Words(
              label: 'Under the title',
              hint: 'Such as your course and section',
              words: look.subtitle ?? schedule.title,
              onChanged: (words) => viewModel.setLook(
                look.copyWith(subtitle: words),
                part: 'subtitle',
              ),
            ),
        ],
        _Words(
          label: 'Note at the bottom',
          hint: 'Such as You can do this!',
          words: look.note ?? design.note,
          onChanged: (words) =>
              viewModel.setLook(look.copyWith(note: words), part: 'note'),
        ),
        if (design.usesFreeDays && design.freeDays)
          _Words(
            label: 'On days without classes',
            hint: 'No classes',
            words: look.freeDay ?? design.freeDay,
            onChanged: (words) => viewModel.setLook(
              look.copyWith(freeDay: words),
              part: 'freeDay',
            ),
          ),
        OptionGroup(
          title: 'Each class shows its',
          children: [
            OptionChips(
              values: ScheduleNames.values,
              selected: look.names,
              labelOf: (value) => value.label,
              onSelected: (value) =>
                  viewModel.setLook(look.copyWith(names: value)),
            ),
          ],
        ),
        OptionSwitch(
          title: 'Rooms',
          value: look.showRoom,
          onChanged: (value) =>
              viewModel.setLook(look.copyWith(showRoom: value)),
        ),
        OptionSwitch(
          title: 'Teachers',
          value: look.showTeacher,
          onChanged: (value) =>
              viewModel.setLook(look.copyWith(showTeacher: value)),
        ),
        OptionSwitch(
          title: '24-hour clock',
          value: look.twentyFourHour,
          onChanged: (value) =>
              viewModel.setLook(look.copyWith(twentyFourHour: value)),
        ),
        OptionSwitch(
          title: '"LockIn Z" in the corner',
          value: look.showCredit,
          onChanged: (value) =>
              viewModel.setLook(look.copyWith(showCredit: value)),
        ),
      ],
    );
  }
}

/// Words to type. Until the user does, those the design has.
class _Words extends StatefulWidget {
  const _Words({
    required this.label,
    required this.hint,
    required this.words,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final String words;
  final ValueChanged<String> onChanged;

  @override
  State<_Words> createState() => _WordsState();
}

class _WordsState extends State<_Words> {
  late final _text = TextEditingController(text: widget.words);

  @override
  void didUpdateWidget(_Words oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Not typed here: undone, or another schedule's.
    if (widget.words != _text.text) _text.text = widget.words;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: _text,
      maxLength: ScheduleDesign.maxWordsLength,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        // The hint shows what's there without words.
        floatingLabelBehavior: FloatingLabelBehavior.always,
        counterText: '',
      ),
      onChanged: widget.onChanged,
    ),
  );
}
