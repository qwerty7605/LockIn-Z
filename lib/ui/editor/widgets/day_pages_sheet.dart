import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_paper.dart';
import 'paper_painter.dart';

/// What the user picked for a planner's day pages.
typedef DayPagesChoice = ({DayPageLayout day, bool clock24});

/// Asks what a planner's day pages have: their parts, the hours of their
/// schedule, and a 12- or 24-hour clock. It starts from [sample], one of
/// the day pages, and shows it as it would look on [pageSize] pages.
Future<DayPagesChoice?> showDayPagesSheet(
  BuildContext context, {
  required PlannerTemplate sample,
  Size pageSize = const Size(595.28, 841.89),
}) => showModalBottomSheet<DayPagesChoice>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => _DayPagesForm(sample: sample, pageSize: pageSize),
);

class _DayPagesForm extends StatefulWidget {
  const _DayPagesForm({required this.sample, required this.pageSize});

  final PlannerTemplate sample;
  final Size pageSize;

  @override
  State<_DayPagesForm> createState() => _DayPagesFormState();
}

class _DayPagesFormState extends State<_DayPagesForm> {
  late DayPageLayout _day = widget.sample.day;
  late bool _clock24 = widget.sample.clock24;

  String _hourName(int hour) => _clock24
      ? '${hour.toString().padLeft(2, '0')}:00'
      : switch (hour) {
          0 => '12 AM',
          12 => '12 PM',
          < 12 => '$hour AM',
          _ => '${hour - 12} PM',
        };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastChoices = [
      for (var h = _day.firstHour + DayPageLayout.fewestHours - 1; h <= 23; h++)
        h,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Day pages', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              "What every day's page has. What you've written on them "
              'stays.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Center(
              child: _Preview(
                template: widget.sample.withDayPages(_day, clock24: _clock24),
                pageSize: widget.pageSize,
              ),
            ),
            const SizedBox(height: 16),
            Text('On the page', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final part in DayPart.values)
                  FilterChip(
                    label: Text(part.label),
                    selected: _day.has(part),
                    onSelected: (on) =>
                        setState(() => _day = _day.withPart(part, on)),
                  ),
              ],
            ),
            if (!_day.has(DayPart.todo)) ...[
              const SizedBox(height: 8),
              Text(
                "Without a to-do list, to-dos print at their hour, and "
                "plans for the whole day don't print.",
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (_day.has(DayPart.schedule)) ...[
              const SizedBox(height: 20),
              Text('Hours', style: theme.textTheme.titleSmall),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      // Their names change with the clock.
                      key: ValueKey(('from', _clock24)),
                      initialValue: _day.firstHour,
                      decoration: const InputDecoration(labelText: 'From'),
                      items: [
                        for (
                          var h = DayPageLayout.earliest;
                          h <= DayPageLayout.latestStart;
                          h++
                        )
                          DropdownMenuItem(value: h, child: Text(_hourName(h))),
                      ],
                      onChanged: (hour) => setState(() {
                        if (hour == null) return;
                        _day = _day.copyWith(
                          firstHour: hour,
                          lastHour: math.max(
                            _day.lastHour,
                            hour + DayPageLayout.fewestHours - 1,
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      // Starts again when the first hour moves it.
                      key: ValueKey(('to', _clock24, _day.lastHour)),
                      initialValue: _day.lastHour,
                      decoration: const InputDecoration(labelText: 'To'),
                      items: [
                        for (final h in lastChoices)
                          DropdownMenuItem(value: h, child: Text(_hourName(h))),
                      ],
                      onChanged: (hour) => setState(() {
                        if (hour != null) {
                          _day = _day.copyWith(lastHour: hour);
                        }
                      }),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            Text('Clock', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('12-hour, 3\u00A0PM')),
                ButtonSegment(value: true, label: Text('24-hour, 15:00')),
              ],
              selected: {_clock24},
              onSelectionChanged: (picked) =>
                  setState(() => _clock24 = picked.single),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(context, (day: _day, clock24: _clock24)),
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// [template]'s page, small.
class _Preview extends StatelessWidget {
  const _Preview({required this.template, required this.pageSize});

  final PlannerTemplate template;
  final Size pageSize;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height < 600 ? 180.0 : 320.0;
    return ExcludeSemantics(
      child: Container(
        width: height * pageSize.width / pageSize.height,
        height: height,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(6),
        ),
        decoration: BoxDecoration(
          color: const Color(PagePaper.white),
          borderRadius: BorderRadius.circular(6),
        ),
        child: CustomPaint(
          painter: PaperPainter(
            PagePaper(template: template),
            pageSize: pageSize,
          ),
        ),
      ),
    );
  }
}
