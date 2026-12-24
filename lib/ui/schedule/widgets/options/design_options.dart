import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/class_schedule.dart';
import '../../../../domain/models/own_schedule_design.dart';
import '../../../../domain/models/schedule_designs.dart';
import '../../../core/menu_label.dart';
import '../../../core/screen_title.dart';
import '../../../core/side_scroll.dart';
import '../../drawing/schedule_pen.dart';
import '../../view_models/schedule_view_model.dart';
import '../schedule_thumb.dart';
import 'option_widgets.dart';

/// A design to pick: one of the app's, or the user's [own].
typedef _Choice = ({
  String name,
  ScheduleDesign design,
  OwnScheduleDesign? own,
});

/// The app's designs of [group], or all of them.
List<_Choice> _templates([ScheduleDesignGroup? group]) => [
  for (final each in scheduleTemplates)
    if (group == null || each.group == group)
      (name: each.name, design: each.design, own: null),
];

List<_Choice> _ownChoices(List<OwnScheduleDesign> designs) => [
  for (final each in designs) (name: each.name, design: each.design, own: each),
];

/// Whether the picture has [choice], one of [choices]. One of the app's also
/// counts when the user changed it since, unless that's one of their own.
bool _isPicked(_Choice choice, ScheduleLook look, List<_Choice> choices) {
  // Words typed for this schedule don't matter, or they're in the design
  // that was just saved.
  bool isSame(_Choice each) =>
      each.design == look.design || each.design == look.designWithWords;
  if (choice.own != null || isSame(choice)) return isSame(choice);
  return choice.design.id == look.design.id &&
      !choices.any((each) => each.own != null && isSame(each));
}

/// Which designs show: a kind of the app's, the user's own, or all.
typedef DesignFilter = ({ScheduleDesignGroup? group, bool isMine});

/// Every design with the user's own classes in it, in a strip to scroll.
class DesignOptions extends StatelessWidget {
  const DesignOptions({
    super.key,
    required this.schedule,
    required this.thumbs,
    required this.filter,
    required this.onFilter,
  });

  final ClassSchedule schedule;
  final ScheduleThumbs thumbs;
  final DesignFilter filter;
  final ValueChanged<DesignFilter> onFilter;

  static const DesignFilter all = (group: null, isMine: false);
  static const DesignFilter mine = (group: null, isMine: true);

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final own = _ownChoices(viewModel.ownDesigns);
    // The last one of the user's may be gone.
    final filter = this.filter.isMine && own.isEmpty ? all : this.filter;
    final choices = [
      if (filter.group == null) ...own,
      if (!filter.isMine) ..._templates(filter.group),
    ];
    final look = schedule.look;
    final template = scheduleDesignOf(look.design.id);
    final pickedOwn = [
      for (final each in own)
        if (_isPicked(each, look, own)) each.own!,
    ].firstOrNull;
    final actions = [
      (
        icon: LucideIcons.layoutGrid,
        label: 'See all',
        onPressed: () => showAllDesigns(context, thumbs),
      ),
      (
        icon: LucideIcons.dices,
        label: 'Surprise me',
        onPressed: viewModel.surprise,
      ),
      if (pickedOwn != null)
        (
          icon: LucideIcons.ellipsis,
          label: 'Rename or delete',
          onPressed: () => _changeOwn(context, pickedOwn),
        )
      else
        (
          icon: LucideIcons.bookmarkPlus,
          label: 'Save as mine',
          onPressed: () => _save(context),
        ),
      if (pickedOwn == null && template != null && template != look.design)
        (
          icon: LucideIcons.rotateCcw,
          label: 'Start it over',
          onPressed: () => viewModel.setDesign(template),
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // What's left beside the kinds and the space at the end.
        final height = constraints.maxHeight - 56 - 8;
        const buttons = 48.0;
        final lowest = _Strip.lowestFor(context, look.size);
        // Where there's no room for a row of buttons, a menu has them.
        final isLow = height - buttons < lowest;
        final kinds = SideScroll(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          children: [
            for (final (label, value) in [
              ('All', all),
              if (own.isNotEmpty) ('Mine', mine),
              for (final group in ScheduleDesignGroup.values)
                (group.label, (group: group, isMine: false)),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: value == filter,
                  onSelected: (_) => onFilter(value),
                ),
              ),
          ],
        );
        return ListView(
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            if (isLow)
              Row(
                children: [
                  Expanded(child: kinds),
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 4),
                    child: PopupMenuButton<VoidCallback>(
                      tooltip: 'More for designs',
                      icon: const Icon(LucideIcons.ellipsisVertical),
                      onSelected: (onPressed) => onPressed(),
                      itemBuilder: (context) => [
                        for (final (:icon, :label, :onPressed) in actions)
                          PopupMenuItem(
                            value: onPressed,
                            child: MenuLabel(icon, label),
                          ),
                      ],
                    ),
                  ),
                ],
              )
            else
              kinds,
            _Strip(
              // Another filter's starts at its own.
              key: ValueKey(filter),
              schedule: schedule,
              thumbs: thumbs,
              choices: choices,
              room: constraints.maxWidth,
              height: math.max(lowest, isLow ? height : height - buttons),
            ),
            if (!isLow)
              SideScroll(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final (:icon, :label, :onPressed) in actions)
                    TextButton.icon(
                      icon: Icon(icon),
                      label: Text(label),
                      onPressed: onPressed,
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  Future<void> _save(BuildContext context) async {
    final viewModel = context.read<ScheduleViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final from = scheduleTemplateOf(schedule.look.design.id)?.name;
    final name = await _askForName(
      context,
      title: 'Save as your own design',
      note:
          'Its colors, background, letters and the rest are kept, to use '
          'again on any schedule.',
      initial: from == null ? 'My design' : 'My $from',
    );
    if (name == null) return;
    final saved = await viewModel.saveDesign(name);
    if (saved != null) onFilter(mine);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          saved == null
              ? 'You have ${OwnScheduleDesign.most} designs already. Delete '
                    'one first.'
              : 'Saved. Find "${saved.name}" under Mine.',
        ),
      ),
    );
  }
}

/// Small pictures of [choices] in as many rows as fit in [height], to
/// scroll sideways. It starts at the picked one, and goes along when another
/// is picked elsewhere.
class _Strip extends StatefulWidget {
  const _Strip({
    super.key,
    required this.schedule,
    required this.thumbs,
    required this.choices,
    required this.room,
    required this.height,
  });

  final ClassSchedule schedule;
  final ScheduleThumbs thumbs;
  final List<_Choice> choices;

  /// How wide it is.
  final double room;
  final double height;

  /// The widest a small picture is, so that a few show side by side.
  static const _widest = 150.0;

  /// The least width of one, to be easy to tap.
  static const _narrowest = 48.0;

  /// The least height for pictures of [size] that are easy to tap and see.
  static double lowestFor(BuildContext context, ScheduleSize size) => math.max(
    136,
    2 * _margin + _narrowest * size.height / size.width + _nameHeight(context),
  );

  /// The space over and under the pictures.
  static const _margin = 8.0;

  /// The height of the name under each, and the space around it.
  static double _nameHeight(BuildContext context) =>
      4 + MediaQuery.textScalerOf(context).scale(12) * 1.5 + 4;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  static const _side = 16.0;
  static const _apart = 10.0;

  ScrollController? _scroll;

  /// How many rows of pictures there are, and how wide each picture is.
  int _rows = 1;
  double _width = 0;

  @override
  void didUpdateWidget(_Strip old) {
    super.didUpdateWidget(old);
    final picked = _pickedIn(widget);
    if (picked < 0 || picked == _pickedIn(old)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(picked));
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// Which of [strip]'s choices is picked, or -1.
  static int _pickedIn(_Strip strip) => strip.choices.indexWhere(
    (each) => _isPicked(each, strip.schedule.look, strip.choices),
  );

  /// How far from the start the picture at [index] is.
  double _placeOf(int index) => _side + index ~/ _rows * (_width + _apart);

  /// How far to scroll to have the picture at [index] in the middle.
  double _middleOf(int index) => startAt(
    from: _placeOf(index),
    to: _placeOf(index) + _width,
    length:
        2 * _side +
        (widget.choices.length / _rows).ceil() * (_width + _apart) -
        _apart,
    room: widget.room,
  );

  /// Scrolls to the picture at [index], unless all of it is in sight.
  void _show(int index) {
    final scroll = _scroll;
    if (!mounted || scroll == null || !scroll.hasClients) return;
    final left = _placeOf(index) - scroll.offset;
    if (left >= 0 && left + _width <= widget.room) return;
    scroll.animateTo(
      _middleOf(index),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedule = widget.schedule;
    final size = schedule.look.size;
    final aspect = size.width / size.height;
    final below = _Strip._nameHeight(context);
    var rows = 1;
    double pictureHeight() =>
        (widget.height - 2 * _Strip._margin - 12 * (rows - 1)) / rows - below;
    while (rows < 4 && pictureHeight() * aspect > _Strip._widest) {
      rows++;
    }
    final width = math.min(
      math.max(_Strip._narrowest, pictureHeight() * aspect),
      _Strip._widest,
    );
    _rows = rows;
    _width = width;
    final scroll = _scroll ??= ScrollController(
      initialScrollOffset: _middleOf(math.max(0, _pickedIn(widget))),
    );
    return SizedBox(
      height: widget.height,
      child: Scrollbar(
        controller: scroll,
        child: GridView.builder(
          controller: scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: _side,
            vertical: _Strip._margin,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: rows,
            mainAxisExtent: width,
            mainAxisSpacing: _apart,
            crossAxisSpacing: 12,
          ),
          itemCount: widget.choices.length,
          itemBuilder: (context, index) => _DesignTile(
            schedule: schedule,
            thumbs: widget.thumbs,
            choice: widget.choices[index],
            isPicked: _isPicked(
              widget.choices[index],
              schedule.look,
              widget.choices,
            ),
            width: width,
            onPicked: (design) =>
                context.read<ScheduleViewModel>().setDesign(design),
          ),
        ),
      ),
    );
  }
}

/// A design with the user's classes in it. One of their own can be renamed
/// or deleted when held, or with the button on it if it [hasMenu].
class _DesignTile extends StatelessWidget {
  const _DesignTile({
    required this.schedule,
    required this.thumbs,
    required this.choice,
    required this.isPicked,
    required this.width,
    this.hasMenu = false,
    required this.onPicked,
  });

  final ClassSchedule schedule;
  final ScheduleThumbs thumbs;
  final _Choice choice;
  final bool isPicked;
  final double width;
  final bool hasMenu;
  final ValueChanged<ScheduleDesign> onPicked;

  @override
  Widget build(BuildContext context) {
    final photo = context.select<ScheduleViewModel, OpenedPhoto?>(
      (viewModel) => viewModel.photo,
    );
    final own = choice.own;
    final colors = Theme.of(context).colorScheme;
    void change() => _changeOwn(context, own!);
    return Align(
      alignment: Alignment.topCenter,
      child: Stack(
        children: [
          OptionTile(
            label: choice.name,
            semanticsLabel: 'Design ${choice.name}',
            selected: isPicked,
            width: width,
            onTap: () => onPicked(choice.design),
            onLongPress: own == null ? null : change,
            child: ScheduleThumb(
              thumbs: thumbs,
              schedule: schedule.copyWith(
                look: schedule.look.copyWith(design: choice.design),
              ),
              photo: photo,
              width: width,
            ),
          ),
          if (own != null && hasMenu)
            Positioned(
              left: 4,
              top: 4,
              child: IconButton(
                tooltip: 'Rename or delete ${own.name}',
                style: IconButton.styleFrom(
                  backgroundColor: colors.surface,
                  side: BorderSide(color: colors.outlineVariant),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size.square(36),
                  padding: EdgeInsets.zero,
                ),
                iconSize: 18,
                icon: const Icon(LucideIcons.ellipsis),
                onPressed: change,
              ),
            ),
        ],
      ),
    );
  }
}

/// Lets the user rename or delete a design of theirs.
Future<void> _changeOwn(BuildContext context, OwnScheduleDesign own) async {
  final viewModel = context.read<ScheduleViewModel>();
  final delete = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    // Half a phone on its side is too low for it.
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                own.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(LucideIcons.pencil),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(context, false),
            ),
            ListTile(
              leading: const Icon(LucideIcons.trash2),
              title: const Text('Delete'),
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    ),
  );
  if (delete == null || !context.mounted) return;
  if (!delete) {
    final name = await _askForName(
      context,
      title: 'Rename the design',
      initial: own.name,
    );
    if (name != null) await viewModel.renameDesign(own.id, name);
    return;
  }
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete ${own.name}?'),
      content: const Text('Schedules that look like it stay as they are.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (sure ?? false) await viewModel.deleteDesign(own.id);
}

Future<String?> _askForName(
  BuildContext context, {
  required String title,
  required String initial,
  String? note,
}) => showDialog<String>(
  context: context,
  builder: (context) => _NameDialog(title: title, initial: initial, note: note),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial, this.note});

  final String title;
  final String initial;
  final String? note;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, _name.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.note case final note?) ...[
            Text(note),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: OwnScheduleDesign.maxNameLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Name',
              counterText: '',
            ),
            onSubmitted: (_) => _done(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _done, child: const Text('Save')),
    ],
  );
}

/// Opens every design on a page of its own, by kind. The one picked goes on
/// the picture.
Future<void> showAllDesigns(BuildContext context, ScheduleThumbs thumbs) async {
  final viewModel = context.read<ScheduleViewModel>();
  final design = await Navigator.of(context).push<ScheduleDesign>(
    MaterialPageRoute(
      builder: (context) => ChangeNotifierProvider.value(
        value: viewModel,
        child: _AllDesigns(thumbs: thumbs),
      ),
    ),
  );
  if (design != null) viewModel.setDesign(design);
}

class _AllDesigns extends StatelessWidget {
  const _AllDesigns({required this.thumbs});

  final ScheduleThumbs thumbs;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final schedule = viewModel.schedule;
    if (schedule == null) return const Scaffold();
    final look = schedule.look;
    final own = _ownChoices(viewModel.ownDesigns);
    final everything = [...own, ..._templates()];
    final aspect = look.size.width / look.size.height;
    final text = Theme.of(context).textTheme;
    final below = 4 + MediaQuery.textScalerOf(context).scale(12) * 1.5 + 4;
    return Scaffold(
      appBar: AppBar(title: ScreenTitle('${scheduleTemplates.length} designs')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // The phone's own bars are over the page at its bottom or sides.
          final bars = MediaQuery.paddingOf(context);
          final across = constraints.maxWidth - bars.horizontal - 32;
          // Three beside each other on a phone, more on a tablet; pictures
          // that are wide need more room.
          final columns = math.max(
            aspect > 1.2 ? 2 : 3,
            (across / (aspect > 1.2 ? 260 : 170)).floor(),
          );
          final width = (across - 12 * (columns - 1)) / columns;
          return CustomScrollView(
            slivers: [
              for (final (title, choices) in [
                if (own.isNotEmpty) ('Mine', own),
                for (final group in ScheduleDesignGroup.values)
                  (group.label, _templates(group)),
              ]) ...[
                SliverPadding(
                  padding:
                      const EdgeInsets.fromLTRB(16, 16, 16, 8) +
                      bars.copyWith(bottom: 0),
                  sliver: SliverToBoxAdapter(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: text.titleMedium),
                    ),
                  ),
                ),
                SliverPadding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16) +
                      bars.copyWith(bottom: 0),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: width / aspect + below,
                    ),
                    itemCount: choices.length,
                    itemBuilder: (context, index) => _DesignTile(
                      schedule: schedule,
                      thumbs: thumbs,
                      choice: choices[index],
                      isPicked: _isPicked(choices[index], look, everything),
                      width: width,
                      hasMenu: true,
                      onPicked: (design) => Navigator.pop(context, design),
                    ),
                  ),
                ),
              ],
              SliverPadding(padding: EdgeInsets.only(bottom: 32 + bars.bottom)),
            ],
          );
        },
      ),
    );
  }
}
