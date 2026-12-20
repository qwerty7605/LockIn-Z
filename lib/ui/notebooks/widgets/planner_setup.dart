import 'package:material_ui/material_ui.dart';

import '../../../domain/models/planner_template.dart';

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
Future<PlannerSetup?> showPlannerSetup(
  BuildContext context, {
  required DateTime today,
}) => showModalBottomSheet<PlannerSetup>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => _PlannerSetupForm(today: today),
);

class _PlannerSetupForm extends StatefulWidget {
  const _PlannerSetupForm({required this.today});

  final DateTime today;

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
  late final _title = TextEditingController();

  String _defaultTitle() {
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
    hasDays: _days,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = _pages.length;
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
            Text('New planner', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'A notebook to write in, with a page for the year, each month '
              'and each week. Your planner entries and study time show on '
              'the right days by themselves.',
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
            DropdownMenu<DateTime>(
              label: const Text('Starts in'),
              expandedInsets: EdgeInsets.zero,
              initialSelection: _start,
              helperText:
                  'It covers 12 months. For a school year, '
                  'start in the month classes begin.',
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
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('A page for each day'),
              subtitle: const Text(
                'With a schedule, a to-do list and notes. Adds about 365 '
                'pages.',
              ),
              value: _days,
              onChanged: (value) => setState(() => _days = value),
            ),
            const SizedBox(height: 8),
            Text('Color', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final accent in PlannerTemplate.accents)
                  Semantics(
                    button: true,
                    selected: accent == _accent,
                    label: 'Planner color',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _accent = accent),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Color(accent),
                          shape: BoxShape.circle,
                          border: accent == _accent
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
