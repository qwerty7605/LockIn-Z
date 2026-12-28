import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook_page.dart';
import '../../core/even.dart';
import '../../core/layout/window_size.dart';
import '../../editor/widgets/day_pages_sheet.dart';

/// What the user picked for a new planner.
typedef PlannerSetup = ({String title, List<PlannerTemplate> pages});

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Asks how a new planner should be: when it starts, the first day of the
/// week, which pages it has, and its color. [today] picks the choices.
/// [spreads] is whether to split pages into spreads at first, as suits
/// tablets.
Future<PlannerSetup?> showPlannerSetup(
  BuildContext context, {
  required DateTime today,
  bool spreads = false,
}) => showModalBottomSheet<PlannerSetup>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => _PlannerSetupForm(today: today, spreads: spreads),
);

class _PlannerSetupForm extends StatefulWidget {
  const _PlannerSetupForm({required this.today, required this.spreads});

  final DateTime today;
  final bool spreads;

  @override
  State<_PlannerSetupForm> createState() => _PlannerSetupFormState();
}

class _PlannerSetupFormState extends State<_PlannerSetupForm> {
  late final _starts = [
    for (var m = -6; m <= 18; m++)
      DateTime(widget.today.year, widget.today.month + m),
  ];
  late DateTime _start = DateTime(widget.today.year, widget.today.month);
  bool _mondayFirst = true;
  bool _weeks = true;
  bool _days = false;
  int _accent = PlannerTemplate.defaultAccent;
  bool _binder = true;
  bool _rainbow = true;
  late bool _spreads = widget.spreads;
  bool _undated = false;
  DayPageLayout _dayPages = const DayPageLayout();
  bool _clock24 = false;
  late final _title = TextEditingController();

  /// What the day pages have, in a few words.
  String _dayPagesSummary() {
    String hour(int h) => _clock24
        ? '${h.toString().padLeft(2, '0')}:00'
        : switch (h) {
            0 => '12 AM',
            12 => '12 PM',
            < 12 => '$h AM',
            _ => '${h - 12} PM',
          };
    final parts = [
      for (final part in DayPart.values)
        if (_dayPages.has(part)) part.label,
    ];
    return [
      if (_dayPages.has(DayPart.schedule))
        '${hour(_dayPages.firstHour)} to ${hour(_dayPages.lastHour)}',
      parts.isEmpty ? 'Nothing printed' : parts.join(', '),
    ].join(' · ');
  }

  Future<void> _pickDayPages() async {
    final choice = await showDayPagesSheet(
      context,
      sample: _pages.first.other(PlannerPageKind.day, _start),
      pageSize: const Size(NotebookPage.a4Width, NotebookPage.a4Height),
    );
    if (choice == null) return;
    setState(() {
      _dayPages = choice.day;
      _clock24 = choice.clock24;
    });
  }

  String _defaultTitle() {
    if (_undated) return 'Undated planner';
    final end = DateTime(_start.year, _start.month + 11);
    return _start.month == 1
        ? 'Planner ${_start.year}'
        : 'Planner ${_start.year}–${end.year % 100}';
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  List<PlannerTemplate> get _pages => PlannerTemplate.book(
    start: _start,
    weekStartsMonday: _mondayFirst,
    accent: _accent,
    hasWeeks: _weeks,
    hasDays: _days && !_undated,
    binder: _binder,
    rainbow: _binder && _rainbow,
    spreads: _binder && _spreads,
    undated: _undated,
    day: _dayPages,
    clock24: _clock24,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = _pages.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 16 + coveredBottom(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New planner', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'A notebook to write in, with pages for the year, each month '
              'and each week, and a page for any day you tap. What is in your '
              'calendar shows on the right days by itself, with your study '
              'time.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              decoration: InputDecoration(
                labelText: 'Name',
                hintText: _defaultTitle(),
                border: const OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLength: 80,
            ),
            const SizedBox(height: 8),
            Text('Look', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Binder')),
                ButtonSegment(value: false, label: Text('Simple')),
              ],
              selected: {_binder},
              onSelectionChanged: (picked) =>
                  setState(() => _binder = picked.single),
            ),
            const SizedBox(height: 4),
            Text(
              _binder
                  ? 'Rings, a cover, and tabs to every month and to the '
                        'to-do list, stickers and notes sections.'
                  : 'Plain pages with tabs beside them.',
              style: theme.textTheme.bodySmall,
            ),
            if (_binder)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Two pages side by side'),
                subtitle: const Text(
                  'For tablets held sideways: each month and week is '
                  'split over two pages, like an open book.',
                ),
                value: _spreads,
                onChanged: (value) => setState(() => _spreads = value),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Undated'),
              subtitle: const Text(
                'You write the dates in, so you can start any time. '
                'What is in your calendar doesn\'t show on it.',
              ),
              value: _undated,
              onChanged: (value) => setState(() => _undated = value),
            ),
            const SizedBox(height: 8),
            if (!_undated) ...[
              DropdownMenu<DateTime>(
                label: const Text('Starts in'),
                expandedInsets: EdgeInsets.zero,
                initialSelection: _start,
                dropdownMenuEntries: [
                  for (final month in _starts)
                    DropdownMenuEntry(
                      value: month,
                      label: '${_monthNames[month.month - 1]} ${month.year}',
                    ),
                ],
                onSelected: (month) {
                  if (month != null) setState(() => _start = month);
                },
              ),
              // Under the menu, whose own help is cut off after one line.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(
                  'It covers 12 months. For a school year, start in the '
                  'month classes begin.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Weeks start on', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Monday')),
                ButtonSegment(value: false, label: Text('Sunday')),
              ],
              selected: {_mondayFirst},
              onSelectionChanged: (picked) =>
                  setState(() => _mondayFirst = picked.single),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('A page for each week'),
              value: _weeks,
              onChanged: (value) => setState(() => _weeks = value),
            ),
            if (!_undated)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Every day\'s page now'),
                subtitle: const Text(
                  'A day gets its page, with a schedule, a to-do list and '
                  'notes, when you first tap it. Turn this on to add them all '
                  'now: about 365 pages.',
                ),
                value: _days,
                onChanged: (value) => setState(() => _days = value),
              ),
            if (!_undated)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Day pages'),
                subtitle: Text(_dayPagesSummary()),
                trailing: const Icon(LucideIcons.chevronRight),
                onTap: _pickDayPages,
              ),
            const SizedBox(height: 8),
            Text('Color', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            EvenWrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (_binder)
                  Semantics(
                    button: true,
                    selected: _rainbow,
                    label: 'Rainbow',
                    child: Tooltip(
                      message: 'Rainbow: a color for each day and month',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _rainbow = true),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: SweepGradient(
                              colors: [
                                for (final color in PlannerTemplate.rainbowDays)
                                  Color(color),
                                Color(PlannerTemplate.rainbowDays.first),
                              ],
                            ),
                            border: Border.all(
                              color: _rainbow
                                  ? theme.colorScheme.onSurface
                                  : theme.colorScheme.outlineVariant,
                              width: _rainbow ? 3 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final accent in PlannerTemplate.accents)
                  Semantics(
                    button: true,
                    selected: accent == _accent && !(_binder && _rainbow),
                    label: 'Planner color',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() {
                        _accent = accent;
                        _rainbow = false;
                      }),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Color(accent),
                          shape: BoxShape.circle,
                          border: accent == _accent && !(_binder && _rainbow)
                              ? Border.all(
                                  color: theme.colorScheme.onSurface,
                                  width: 3,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(context, (
                title: _title.text.trim().isEmpty
                    ? _defaultTitle()
                    : _title.text.trim(),
                pages: _pages,
              )),
              child: Text('Create, $count pages'),
            ),
          ],
        ),
      ),
    );
  }
}
